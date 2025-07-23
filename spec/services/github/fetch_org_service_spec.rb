require "rails_helper"
require "webmock/rspec"

RSpec.describe Github::FetchOrgService do
  let(:org_name) { "docker" }
  let(:org_url) { "https://api.github.com/orgs/#{org_name}" }

  context "when the organization exists" do
    let(:org_response) { { login: org_name, id: 123, name: "Docker" }.to_json }

    before do
      stub_request(:get, org_url)
        .to_return(status: 200, body: org_response, headers: { "Content-Type" => "application/json" })
    end

    it "returns the organization data as a hash" do
      result = described_class.call(org_name)
      expect(result).to include("login" => org_name, "id" => 123, "name" => "Docker")
    end
  end

  context "when the organization does not exist" do
    before do
      stub_request(:get, org_url)
        .to_return(status: 404, body: "", headers: {})
    end

    it "raises OrganizationNotFoundError" do
      expect { described_class.call(org_name) }.to raise_error(Github::OrganizationNotFoundError)
    end
  end

  context "when the API returns an error" do
    before do
      stub_request(:get, org_url)
        .to_return(status: 500, body: "Internal Server Error", headers: {})
    end

    it "raises a generic error" do
      expect { described_class.call(org_name) }.to raise_error(RuntimeError, /GitHub API error/)
    end
  end
end
