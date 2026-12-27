//! A lossless index for the preset's KDL subset. Niri validates the resulting file.
use super::{Result, unsupported};
use std::ops::Range;

#[derive(Debug)]
pub(crate) struct Node<'a> {
    pub name: &'a str,
    pub disabled: Option<usize>,
    pub token: Range<usize>,
    pub args: Vec<Range<usize>>,
    pub children: Vec<Node<'a>>,
    pub block: Option<Range<usize>>,
}

impl<'a> Node<'a> {
    pub fn body(&self) -> Result<Range<usize>> {
        self.block.clone().ok_or_else(unsupported)
    }
    pub fn single(&self, name: &str) -> Result<Option<&Self>> {
        let mut matches = self.children.iter().filter(|n| n.name == name);
        let first = matches.next();
        if matches.next().is_some() {
            return Err(unsupported());
        }
        Ok(first)
    }
    pub fn span(&self) -> Range<usize> {
        self.token.start
            ..self.block.as_ref().map_or_else(
                || self.args.last().unwrap_or(&self.token).end,
                |b| b.end + 1,
            )
    }
}

pub(crate) fn parse(text: &str) -> Result<Node<'_>> {
    parse_root(text, false)
}

pub(super) fn parse_root(text: &str, include_disabled: bool) -> Result<Node<'_>> {
    let mut cur = 0;
    let children = nodes(text, &mut cur, 0, include_disabled)?;
    Ok(Node {
        name: "",
        disabled: None,
        token: 0..0,
        args: vec![],
        children,
        block: Some(0..text.len()),
    })
}

fn nodes<'a>(
    s: &'a str,
    i: &mut usize,
    depth: usize,
    include_disabled: bool,
) -> Result<Vec<Node<'a>>> {
    if depth > 64 {
        return Err(unsupported());
    }
    let bytes = s.as_bytes();
    let mut out = vec![];
    let mut pending: Option<Node<'_>> = None;
    let mut skip = None;
    while *i < s.len() {
        let start = *i;
        let c = bytes[start];
        *i += 1;
        match c {
            b' ' | b'\t' | b'\r' => continue,
            b'/' if bytes.get(*i) == Some(&b'/') => {
                *i += s[*i..].find('\n').unwrap_or(s.len() - *i);
            }
            b'/' if bytes.get(*i) == Some(&b'*') => {
                let end = s[*i + 1..].find("*/").ok_or_else(unsupported)?;
                if s[*i + 1..*i + 1 + end].contains("/*") {
                    return Err(unsupported());
                }
                *i += end + 3;
            }
            b'/' if bytes.get(*i) == Some(&b'-') && pending.is_none() => {
                skip = Some(start);
                *i += 1;
            }
            b';' | b'\n' | b'}' => {
                if let Some(node) = pending.take() {
                    if skip.is_none() || include_disabled {
                        out.push(node);
                    }
                    skip = None;
                }
                if c == b'}' {
                    return if depth > 0 {
                        Ok(out)
                    } else {
                        Err(unsupported())
                    };
                }
            }
            b'{' => {
                let node = pending.as_mut().ok_or_else(unsupported)?;
                if node.block.is_some() {
                    return Err(unsupported());
                }
                node.children = nodes(s, i, depth + 1, false)?;
                node.block = Some(start + 1..*i - 1);
            }
            b'/' | b'\\' => return Err(unsupported()),
            _ => {
                if c == b'"' {
                    loop {
                        let b = *bytes.get(*i).ok_or_else(unsupported)?;
                        *i += 1;
                        match b {
                            b'"' => break,
                            b'\\' => *i += 1,
                            _ => (),
                        }
                    }
                } else {
                    while let Some(b) = bytes.get(*i) {
                        if b.is_ascii_whitespace() || b"{};/\"\\".contains(b) {
                            break;
                        }
                        *i += 1;
                    }
                    if bytes.get(*i) == Some(&b'"') && s[start..*i].trim_end_matches('#') == "r" {
                        return Err(unsupported());
                    }
                }
                let token = start..*i;
                if let Some(node) = pending.as_mut() {
                    if node.block.is_some() {
                        return Err(unsupported());
                    }
                    node.args.push(token);
                } else {
                    pending = Some(Node {
                        disabled: skip,
                        name: s[token.clone()].trim_matches('"'),
                        token,
                        args: vec![],
                        children: vec![],
                        block: None,
                    });
                }
            }
        }
    }
    if depth != 0 {
        return Err(unsupported());
    }
    if let Some(node) = pending
        && (skip.is_none() || include_disabled)
    {
        out.push(node);
    }
    Ok(out)
}
