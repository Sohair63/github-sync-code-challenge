module Github
  class FetchOrgService < BaseService
    attr_reader :org_name

    def initialize(org_name)
      @org_name = org_name
    end

    def call
      response = fetch_org_data
      parse_response(response)
    end

    private

    def fetch_org_data
      github_connection.get("/orgs/#{org_name}")
    end

    def parse_response(response)
      case response.status
      when 200
        JSON.parse(response.body)
      when 404
        raise OrganizationNotFoundError, "GitHub organization '#{org_name}' not found."
      else
        raise "GitHub API error: #{response.status} - #{response.body}"
      end
    end

    def github_connection
      super
    end
  end

  class OrganizationNotFoundError < StandardError; end
end
