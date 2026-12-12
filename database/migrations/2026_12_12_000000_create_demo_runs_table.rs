// RAILWAY STARTER: the table the demo job writes to.
use laravel::db::Transaction;

pub async fn migrate(tx: &mut Transaction<'_>) -> laravel::Result<()> {
    tx.schema()
        .create("demo_runs", |table| {
            table.id();
            table.string("dispatched_at");
            table.timestamp("ran_at");
            table.timestamps();

            table.index(["ran_at"]);
        })
        .await
}
