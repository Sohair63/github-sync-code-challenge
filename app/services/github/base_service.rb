# frozen_string_literal: true

module Github
  class BaseService
    def self.call(*, &)
      new(*, &).call
    end

    private

    def github_connection
      Faraday.new(url: "https://api.github.com") do |conn|
        conn.headers["Accept"] = "application/vnd.github+json"
        conn.headers["User-Agent"] = "GithubSyncService"
        # If you need authentication, add:
        # conn.headers['Authorization'] = "Bearer ", ENV['GITHUB_TOKEN']
      end
    end
  end
end
