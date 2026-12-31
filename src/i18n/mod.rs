//! Compile-time catalog shared by the standalone core and the CLI.
//! Keep command names, configuration keys and IPC error codes independent of it.

mod ru;
pub(crate) use ru::*;
