mod app;
pub mod config;
mod console;
pub mod events;
pub mod http;
// RAILWAY STARTER: the demo job.
pub mod jobs;
pub mod listeners;
pub mod models;
pub mod routes;
#[path = "../database/seeders/mod.rs"]
pub mod seeders;
pub mod testing;

pub use app::{configure, create};
