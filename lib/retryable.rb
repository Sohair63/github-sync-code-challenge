# frozen_string_literal: true

module Retryable
  def with_retries(max_attempts: 3, base_sleep: 1.0, on: [Faraday::TimeoutError, Faraday::ConnectionFailed])
    attempts = 0
    begin
      yield
    rescue *on => error
      attempts += 1
      retry if attempts < max_attempts && (sleep base_sleep * attempts)
      raise error
    end
  end
end
