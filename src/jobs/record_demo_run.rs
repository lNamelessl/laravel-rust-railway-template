// RAILWAY STARTER: the demo job.
//
// The scheduler puts this job on the queue once a minute, and a queue worker runs it.
// Every run is stored as a row in `demo_runs`, so a row appearing each minute shows that
// the scheduler and the worker are both working.
use laravel::db;
use laravel::prelude::*;
use laravel::queue::{Queueable, job};

#[derive(Queueable)]
pub struct RecordDemoRun {
    /// When the scheduler put this run on the queue (RFC 3339, UTC).
    pub dispatched_at: String,
}

#[job]
impl RecordDemoRun {
    async fn handle(self) -> laravel::Result<()> {
        let now = laravel::now();

        db::table("demo_runs")
            .insert(db::values! {
                dispatched_at: self.dispatched_at,
                ran_at: now.timestamp(),
            })
            .await?;

        // Keep a week of runs.
        db::table("demo_runs")
            .filter(db::col("ran_at").lt(now.minus(7.days()).timestamp()))
            .delete()
            .await?;

        Ok(())
    }
}
