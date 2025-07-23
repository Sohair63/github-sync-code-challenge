require "rails_helper"
require "webmock/rspec"

RSpec.describe Github::FetchOrgUsersService do
  let(:org_name) { "docker" }
  let(:users_url) { "https://api.github.com/orgs/#{org_name}/members" }

  context "when the organization has users (single page)" do
    let(:users_response) { [{ login: "user1", id: 1 }, { login: "user2", id: 2 }].to_json }

    before do
      stub_request(:get, users_url)
        .with(query: hash_including(per_page: "100", page: "1"))
        .to_return(status: 200, body: users_response, headers: { "Content-Type" => "application/json" })
    end

    it "returns an array of user hashes" do
      result = described_class.call(org_name)
      expect(result).to be_an(Array)
      expect(result.size).to eq(2)
      expect(result.first).to include("login" => "user1", "id" => 1)
    end
  end

  context "when the organization has users (multiple pages)" do
    let(:page1_response) { Array.new(100) { |i| { login: "user#{i + 1}", id: i + 1 } }.to_json }
    let(:page2_response) { [{ login: "user101", id: 101 }].to_json }

    before do
      stub_request(:get, users_url)
        .with(query: hash_including(per_page: "100", page: "1"))
        .to_return(status: 200, body: page1_response, headers: { "Content-Type" => "application/json" })
      stub_request(:get, users_url)
        .with(query: hash_including(per_page: "100", page: "2"))
        .to_return(status: 200, body: page2_response, headers: { "Content-Type" => "application/json" })
    end

    it "fetches all pages and returns all users" do
      result = described_class.call(org_name)
      expect(result.size).to eq(101)
      expect(result.last).to include("login" => "user101", "id" => 101)
    end
  end

  context "when the organization does not exist" do
    before do
      stub_request(:get, users_url)
        .with(query: hash_including(per_page: "100", page: "1"))
        .to_return(status: 404, body: "", headers: {})
    end

    it "raises OrganizationNotFoundError" do
      expect { described_class.call(org_name) }.to raise_error(Github::OrganizationNotFoundError)
    end
  end

  context "when the API returns an error" do
    before do
      stub_request(:get, users_url)
        .with(query: hash_including(per_page: "100", page: "1"))
        .to_return(status: 500, body: "Internal Server Error", headers: {})
    end

    it "raises a generic error" do
      expect { described_class.call(org_name) }.to raise_error(RuntimeError, /GitHub API error/)
    end
  end
end
