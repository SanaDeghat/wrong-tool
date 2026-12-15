require_relative "boot"

require "rails/all"
require_relative "../lib/middleware/posthog_session_cookie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module WrongTool
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets middleware tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Consoles sold out at their store (Console#sold_out?): on the shelf as sold out, and nobody can pick or buy one
    # until it's back. Take an id out when it's back in stock. (Tests start with none: see config/environments/test.rb.)
    config.x.sold_out = %w[miyoo]

    # Before posthog-rails' PostHog::Rails::RequestContext, which it also puts before ShowExceptions, but later.
    config.middleware.insert_before ActionDispatch::ShowExceptions, PosthogSessionCookie
  end
end
