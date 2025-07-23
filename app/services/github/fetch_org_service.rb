module Github
  class FetchOrgService < BaseService
    class OrganizationNotFoundError < StandardError; end

    attr_reader :org_name

    def initialize(org_name)
      @org_name = org_name
    end

    def call
      response = github_get("/orgs/#{org_name}")
      handle_response(response)
    end

    private

    def handle_response(response)
      case response.status
      when 200
        parse_body(response.body)
      when 404
        raise OrganizationNotFoundError, "GitHub organization '#{org_name}' not found."
      else
        raise "GitHub API error: #{response.status} - #{response.body}"
      end
    end

    def parse_body(body)
      JSON.parse(body)
    end
  end
end
