use std::sync::{Once, OnceLock};

use laravel::Application;
use laravel::axum::body::Body;
use laravel::axum::http::Response;
use laravel::config::Env;
use laravel::runtime::{Workers, worker};

#[worker::event(fetch)]
async fn fetch(
    request: worker::HttpRequest,
    env: worker::Env,
    context: worker::Context,
) -> worker::Result<Response<Body>> {
    static PANIC_HOOK: Once = Once::new();
    PANIC_HOOK.call_once(|| std::panic::set_hook(Box::new(|info| worker::console_error!("{info}"))));

    static APP: OnceLock<Application> = OnceLock::new();
    let app = APP.get_or_init(|| {
        crate::configure()
            .runtime(Workers)
            .replace_env(Env::from_workers(&env))
            .with_views(|views, _| {
                views
                    .directory(laravel::embed!("resources/views"))
                    .vite_manifest(include_str!("../public/build/manifest.json"));
            })
            .create()
    });

    app.fetch(request, env, context).await
}
