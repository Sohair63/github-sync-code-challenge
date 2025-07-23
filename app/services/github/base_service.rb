# frozen_string_literal: true

module Github
  class OrganizationNotFoundError < StandardError; end

  class RateLimitRetryError < StandardError; end

  class BaseService
    BASE_URL = "https://api.github.com"

    def self.call(*, &)
      new(*, &).call
    end

    private

    def github_connection
      Faraday.new(url: BASE_URL) do |conn|
        conn.headers["Accept"] = "application/vnd.github+json"
        conn.headers["User-Agent"] = "GithubSyncService"
        # If you need authentication, add:
        # PAT directly for better rate limit
        # by default you will get 60 requests per hour per IP address
        # conn.headers["Authorization"] = ENV['GITHUB_TOKEN']
        # conn.headers['Authorization'] = "Bearer ", ENV['GITHUB_TOKEN']
      end
    end

    def github_get(path, params = {})
      with_rate_limit_handling do
        github_connection.get(path, params)
      end
    end

    def with_rate_limit_handling(max_retries: 3)
      attempts = 0
      begin
        response = yield
        if response.status == 403 && response.headers["X-RateLimit-Remaining"] == "0"
          reset_time = Time.zone.at(response.headers["X-RateLimit-Reset"].to_i)
          wait_seconds = [reset_time - Time.current, 0].max

          Rails.logger.warn("GitHub rate limit hit. Sleeping for #{wait_seconds} seconds.")

          sleep wait_seconds

          attempts += 1

          raise RateLimitRetryError if attempts < max_retries
          raise "GitHub rate limit exceeded and max retries reached."
        end
        response
      rescue RateLimitRetryError
        retry
      end
    end
  end
end
