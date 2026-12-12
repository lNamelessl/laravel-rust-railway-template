use laravel::config::Section;

#[derive(Debug, Clone, Section)]
pub struct Sentry {
    #[env("SENTRY_DSN")]
    pub dsn: Option<String>,
}

// RAILWAY STARTER: the switch of the starter's demo job, read from STARTER_DEMO. The
// scheduler dispatches the job once a minute while this is on (see `src/console/mod.rs`).
#[derive(Debug, Clone, Section)]
pub struct StarterDemo {
    #[env("STARTER_DEMO", default = true)]
    pub enabled: bool,
}
