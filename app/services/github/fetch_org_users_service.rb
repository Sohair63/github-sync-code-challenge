module Github
  class FetchOrgUsersService < BaseService
    class OrganizationNotFoundError < StandardError; end

    USERS_PER_PAGE = 100

    attr_reader :org_name

    def initialize(org_name)
      @org_name = org_name
    end

    def call
      fetch_all_users
    end

    private

    def fetch_all_users
      users = []
      page = 1

      loop do
        page_users = fetch_users_page(page)
        users.concat(page_users)
        break if page_users.size < USERS_PER_PAGE
        page += 1
      end

      users
    end

    def fetch_users_page(page)
      response = github_get("/orgs/#{org_name}/members", per_page: USERS_PER_PAGE, page: page)
      handle_response(response)
    end

    def handle_response(response)
      case response.status
      when 200
        JSON.parse(response.body)
      when 404
        raise OrganizationNotFoundError, "GitHub organization '#{org_name}' not found when fetching users."
      else
        raise "GitHub API error: #{response.status} - #{response.body}"
      end
    end
  end
end
