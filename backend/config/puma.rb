# This configuration file will be evaluated by Puma. The top-level methods that
# are invoked here are part of Puma's configuration DSL. For more information
# about methods provided by the DSL, see https://puma.io/puma/Puma/DSL.html.
#
# Puma starts a configurable number of processes (workers) and each process
# serves each request in a thread from an internal thread pool.
#
# You can control the number of workers using ENV["WEB_CONCURRENCY"]. You
# should only set this value when you want to run 2 or more workers. The
# default is already 1.
#
# The ideal number of threads per worker depends both on how much time the
# application spends waiting for IO operations and on how much you wish to
# prioritize throughput over latency.
#
# As a rule of thumb, increasing the number of threads will increase how much
# traffic a given process can handle (throughput), but due to CRuby's
# Global VM Lock (GVL) it has diminishing returns and will degrade the
# response time (latency) of the application.
#
# The default is set to 3 threads as it's deemed a decent compromise between
# throughput and latency for the average Rails application.
#
# Any libraries that use a connection pool or another resource pool should
# be configured to provide at least as many connections as the number of
# threads. This includes Active Record's `pool` parameter in `database.yml`.
threads_count = ENV.fetch("RAILS_MAX_THREADS", 3)
threads threads_count, threads_count

# Specifies the `port` that Puma will listen on to receive requests.
# Nutriforma uses 5002 in development to avoid clashing with other local
# Rails apps (which use the default 3000).
port ENV.fetch("PORT", 5002)

# Allow puma to be restarted by `bin/rails restart` command.
plugin :tmp_restart

# Run the Solid Queue supervisor inside of Puma for single-server deployments
plugin :solid_queue if ENV["SOLID_QUEUE_IN_PUMA"]

# Single-service deploys have no separate worker (docs/04-stack/despliegue-render.md):
# with SIDEKIQ_EMBEDDED=1 Sidekiq runs inside this Puma process, with the same
# default queue and the sidekiq-cron schedule a `bundle exec sidekiq` server gets.
# Single mode only: with WEB_CONCURRENCY workers each one would need its own.
if ENV["SIDEKIQ_EMBEDDED"] == "1"
  embedded_sidekiq = nil

  after_booted do
    embedded_sidekiq = Sidekiq.configure_embed do |config|
      config.concurrency = Integer(ENV.fetch("SIDEKIQ_CONCURRENCY", 2))
    end
    embedded_sidekiq.run
  end

  # Puma fires this from its signal handler, where Sidekiq's shutdown cannot
  # take the locks it needs: stop from a thread and wait for it.
  after_stopped { Thread.new { embedded_sidekiq&.stop }.join }
end

# Specify the PID file. Defaults to tmp/pids/server.pid in development.
# In other environments, only set the PID file if requested.
pidfile ENV["PIDFILE"] if ENV["PIDFILE"]
