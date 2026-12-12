use std::io::{BufRead, Read};

#[derive(Debug, PartialEq)]
pub enum Request {
    State,
    Reset,
    Submit { device: usize, count: u8 },
}

#[derive(Debug, PartialEq)]
pub enum Error {
    BadRequest,
    NotFound,
}

use Error::{BadRequest, NotFound};

fn token(s: &str) -> bool {
    !s.is_empty()
        && s.bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"!#$%&'*+-.^_`|~".contains(&b))
}

fn line(reader: &mut impl BufRead) -> Result<String, Error> {
    let mut line = String::new();
    reader.read_line(&mut line).map_err(|_| BadRequest)?;
    if !line.ends_with("\r\n") {
        return Err(BadRequest);
    }
    line.truncate(line.len() - 2);
    if line.bytes().any(|b| b.is_ascii_control() && b != b'\t') {
        return Err(BadRequest);
    }
    Ok(line)
}

pub fn read_request(reader: &mut impl BufRead) -> Result<Request, Error> {
    let start = line(reader)?;
    let mut fields = start.split(' ');
    let (Some(method), Some(path), Some("HTTP/1.1"), None) =
        (fields.next(), fields.next(), fields.next(), fields.next())
    else {
        return Err(BadRequest);
    };
    if !token(method) || path.is_empty() || path.contains('\t') {
        return Err(BadRequest);
    }

    let mut length = None;
    loop {
        let header = line(reader)?;
        if header.is_empty() {
            break;
        }
        let (name, value) = header.split_once(':').ok_or(BadRequest)?;
        if !token(name) || name.eq_ignore_ascii_case("Transfer-Encoding") {
            return Err(BadRequest);
        }
        if name.eq_ignore_ascii_case("Content-Length") {
            let value = value.trim_matches([' ', '\t']);
            if length.is_some() || !value.bytes().all(|b| b.is_ascii_digit()) {
                return Err(BadRequest);
            }
            length = Some(value.parse::<u64>().map_err(|_| BadRequest)?);
        }
    }

    // Grow only as bytes arrive, even if the peer declares a huge body.
    let length = length.map_or(0, |n| n);
    let mut body = String::new();
    reader
        .take(length)
        .read_to_string(&mut body)
        .map_err(|_| BadRequest)?;
    if body.len() as u64 != length {
        return Err(BadRequest);
    }
    match (method, path) {
        ("GET", "/state") if body.is_empty() => Ok(Request::State),
        ("POST", "/reset") if body.is_empty() => Ok(Request::Reset),
        ("GET", "/state") | ("POST", "/reset") => Err(BadRequest),
        ("POST", "/submit") => submit(&body),
        _ => Err(NotFound),
    }
}

fn trim(s: &str) -> &str {
    s.trim_matches([' ', '\t', '\r', '\n'])
}

// API.md permits just two literal keys and single-digit values.
fn submit(body: &str) -> Result<Request, Error> {
    fn field(s: &str) -> Result<(&str, u8), Error> {
        let (key, value) = s.split_once(':').ok_or(BadRequest)?;
        let value = match trim(value).as_bytes() {
            b"-0" => 0,
            [digit @ b'0'..=b'3'] => digit - b'0',
            _ => return Err(BadRequest),
        };
        Ok((trim(key), value))
    }
    let object = trim(body)
        .strip_prefix('{')
        .and_then(|s| s.strip_suffix('}'))
        .ok_or(BadRequest)?;
    let (first, second) = object.split_once(',').ok_or(BadRequest)?;
    let (device, count) = match (field(first)?, field(second)?) {
        (("\"device\"", d), ("\"count\"", c)) | (("\"count\"", c), ("\"device\"", d)) => (d, c),
        _ => return Err(BadRequest),
    };
    if device > 1 {
        return Err(BadRequest);
    }
    Ok(Request::Submit {
        device: device.into(),
        count,
    })
}

#[derive(Debug, PartialEq)]
pub struct Snapshot {
    pub counts: [u8; 2],
    pub stale: bool,
}

pub fn response(result: Result<Snapshot, Error>) -> String {
    let marker = if matches!(&result, Ok(snapshot) if snapshot.stale) {
        "Tally-Stale: 1\r\n"
    } else {
        ""
    };
    let (status, body) = match result {
        Ok(Snapshot { counts: [a, b], .. }) => (
            "200 OK",
            format!(r#"{{"total":{},"counts":[{a},{b}]}}"#, a + b),
        ),
        Err(BadRequest) => ("400 Bad Request", r#"{"error":"bad_request"}"#.to_owned()),
        Err(NotFound) => ("404 Not Found", r#"{"error":"not_found"}"#.to_owned()),
    };
    format!(
        "HTTP/1.1 {status}\r\nContent-Type: application/json\r\nContent-Length: {}\r\n{marker}Connection: close\r\n\r\n{body}",
        body.len()
    )
}
