module GithubSyncService
  class << self
    def sync(org_name:)
      with_retries(max_attempts: 3, base_sleep: 1.0) do
        org_data = Github::FetchOrgService.call(org_name)
        users_data = Github::FetchOrgUsersService.call(org_name)

        ActiveRecord::Base.transaction do
          Rails.logger.info "[GithubSync] Upserting organization #{org_data["login"]}"
          org = upsert_org(org_data)

          Rails.logger.info "[GithubSync] Upserting #{users_data.size} users for org #{org.login}"
          upsert_users(users_data, org)

          Rails.logger.info "[GithubSync] Removing stale users for org #{org.login}"
          remove_stale_users(users_data, org)
        end
      end
    rescue Github::OrganizationNotFoundError => error
      Rails.logger.warn "[GithubSync] Organization not found: #{org_name}"
      raise error
    rescue => error
      Rails.logger.error "[GithubSync] Sync failed for org #{org_name}: #{error.class} - #{error.message}"
      raise "Sync failed: #{error.message}"
    end

    private

    def upsert_org(data)
      GithubOrg.find_or_initialize_by(source_org_id: data["id"].to_s).tap do |org|
        org.assign_attributes(
          name: data["name"],
          login: data["login"],
          description: data["description"],
          url: data["html_url"] || data["url"],
          avatar_url: data["avatar_url"],
        )
        org.save!
      end
    end

    def upsert_users(users_data, org)
      now = Time.current

      rows = users_data.map do |user|
        {
          source_user_id: user["id"].to_s,
          github_org_id: org.id,
          login: user["login"],
          avatar_url: user["avatar_url"],
          user_type: user["type"],
          created_at: now,
          updated_at: now,
        }
      end

      # rubocop:disable Rails/SkipsModelValidations
      GithubUser.upsert_all(
        rows,
        unique_by: [:source_user_id, :github_org_id],
        update_only: [:login, :avatar_url, :user_type, :updated_at],
      )
      # rubocop:enable Rails/SkipsModelValidations
    end

    def remove_stale_users(users_data, org)
      current_ids = users_data.map { |u| u["id"].to_s }
      deleted_count = org.github_users.where.not(source_user_id: current_ids).destroy_all.count
      Rails.logger.info "[GithubSync] Removed #{deleted_count} stale users for org #{org.login}"
    end

    def with_retries(max_attempts:, base_sleep:)
      attempts = 0
      begin
        yield
      rescue Faraday::TimeoutError, Faraday::ConnectionFailed => e
        attempts += 1
        if attempts < max_attempts
          sleep base_sleep * attempts
          Rails.logger.warn "[GithubSync] Retrying after error (attempt #{attempts}): #{e.class}"
          retry
        else
          Rails.logger.error "[GithubSync] Giving up after #{attempts} attempts: #{e.class}"
          raise
        end
      end
    end
  end
end
