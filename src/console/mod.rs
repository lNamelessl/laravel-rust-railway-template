mod inspire;

use laravel::config::Config;
use laravel::schedule::{self, Schedule};

use crate::config::services::StarterDemo;
use crate::jobs::RecordDemoRun;

#[schedule::tasks]
fn schedule(schedule: &mut Schedule, config: &Config) {
    schedule.command("inspire").hourly();

    // RAILWAY STARTER: once a minute, put the demo job on the queue so a worker records a
    // row in `demo_runs`. Set STARTER_DEMO=false on the scheduler service to switch it off.
    // The job is built in a callback, which runs inside `schedule:run`, because the
    // application's clock is only available while a command or a request runs.
    if config.section::<StarterDemo>().enabled {
        schedule.call(dispatch_demo_run).every_minute();
    }
}

async fn dispatch_demo_run() -> laravel::Result<()> {
    RecordDemoRun {
        dispatched_at: laravel::now().timestamp().to_string(),
    }
    .dispatch()
    .await?;

    Ok(())
}
