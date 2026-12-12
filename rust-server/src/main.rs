mod http;

use std::env;
use std::io::{self, BufReader, Write};
use std::net::{Ipv4Addr, TcpListener, TcpStream};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::Duration;

use http::{Error, Request, Snapshot};

struct Tally {
    counts: Mutex<[u8; 2]>,
    assign: bool,
}

impl Tally {
    fn apply(&self, request: Request) -> Result<Snapshot, Error> {
        let mut counts = self.counts.lock().map_err(|_| Error::BadRequest)?;
        let mut stale = false;
        match request {
            Request::State => {}
            Request::Reset => *counts = [0, 0],
            Request::Submit { device, count } => {
                let old = counts.get_mut(device).ok_or(Error::BadRequest)?;
                stale = count < *old;
                *old = if self.assign { count } else { count.max(*old) };
            }
        }
        Ok(Snapshot {
            counts: *counts,
            stale,
        })
    }
}

fn serve(mut stream: TcpStream, tally: &Tally) -> io::Result<()> {
    stream.set_read_timeout(Some(Duration::from_secs(5)))?;
    let result = http::read_request(&mut BufReader::new(&stream)).and_then(|r| tally.apply(r));
    stream.write_all(http::response(result).as_bytes())
}

fn port() -> Result<u16, &'static str> {
    let args: Vec<_> = env::args_os().skip(1).collect();
    let value = match args.as_slice() {
        [] => match env::var_os("TALLY_PORT") {
            Some(value) => value,
            None => return Ok(8080),
        },
        [flag, value] if flag == "--port" => value.clone(),
        _ => return Err("usage: rust-server [--port N]"),
    };
    value
        .to_str()
        .filter(|s| s.bytes().all(|b| b.is_ascii_digit()))
        .and_then(|s| s.parse().ok())
        .filter(|&n| n > 0)
        .ok_or("expected a decimal port from 1 through 65535")
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, port()?))?;
    let tally = Arc::new(Tally {
        counts: Mutex::new([0, 0]),
        assign: env::var("TALLY_BUG").as_deref() == Ok("assign"),
    });
    for connection in listener.incoming() {
        let stream = connection?;
        let tally = Arc::clone(&tally);
        thread::Builder::new().spawn(move || {
            if let Err(error) = serve(stream, &tally) {
                eprintln!("connection failed: {error}");
            }
        })?;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reordered_submissions_keep_the_peak_unless_assignment_is_enabled() {
        for (assign, expected) in [(false, [2, 3]), (true, [1, 3])] {
            let tally = Tally {
                counts: Mutex::new([0, 0]),
                assign,
            };
            let submit = |device, count| tally.apply(Request::Submit { device, count });
            let reply = |counts, stale| Ok(Snapshot { counts, stale });
            assert_eq!(submit(1, 3), reply([0, 3], false));
            assert_eq!(submit(0, 2), reply([2, 3], false));
            assert_eq!(submit(0, 1), reply(expected, true));
            assert_eq!(tally.apply(Request::State), reply(expected, false));
            assert_eq!(tally.apply(Request::Reset), reply([0, 0], false));
        }
    }

    #[test]
    fn one_byte_reads_require_a_complete_integer_submission() {
        let read = |value: &str, extra_bytes| {
            let body = format!("{{\n\"count\" : {value}, \"device\": 1}}\r\n");
            let message = format!(
                "POST /submit HTTP/1.1\r\ncontent-Length: {}\r\n\r\n{body}",
                body.len() + extra_bytes
            );
            http::read_request(&mut BufReader::with_capacity(1, message.as_bytes()))
        };
        assert_eq!(
            read("2", 0),
            Ok(Request::Submit {
                device: 1,
                count: 2
            })
        );
        assert_eq!(read("2", 1), Err(Error::BadRequest));
        for value in ["true", "01", "2.0", "2e0", "-1", "4"] {
            assert_eq!(read(value, 0), Err(Error::BadRequest), "{value}");
        }
    }
}
