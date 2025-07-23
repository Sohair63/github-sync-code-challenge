require "rails_helper"
require "webmock/rspec"

RSpec.describe GithubSyncService do
  let(:org_name) { "docker" }
  let(:org_url) { "https://api.github.com/orgs/#{org_name}" }
  let(:users_url) { "https://api.github.com/orgs/#{org_name}/members" }
  let(:org_response) do
    {
      login: org_name,
      id: 123,
      name: "Docker",
      description: "Test org",
      html_url: "https://github.com/docker",
      avatar_url: "https://avatars.githubusercontent.com/u/123?v=4",
    }.to_json
  end
  let(:users_response) do
    [
      { login: "user1", id: 1, avatar_url: "https://avatars.githubusercontent.com/u/1?v=4", type: "User" },
      { login: "user2", id: 2, avatar_url: "https://avatars.githubusercontent.com/u/2?v=4", type: "User" },
    ].to_json
  end

  before do
    GithubOrg.delete_all
    GithubUser.delete_all
  end

  describe ".sync" do
    context "when the org and users do not exist" do
      before do
        stub_request(:get, org_url).to_return(status: 200, body: org_response,
          headers: { "Content-Type" => "application/json" })
        stub_request(:get, users_url).with(query: hash_including(per_page: "100", page: "1")).to_return(status: 200,
          body: users_response, headers: { "Content-Type" => "application/json" })
      end

      it "creates the org and users" do
        expect {
          described_class.sync(org_name: org_name)
        }.to change(GithubOrg, :count).by(1).and change(GithubUser, :count).by(2)
        org = GithubOrg.find_by(login: org_name)
        expect(org).to be_present
        expect(org.github_users.pluck(:login)).to match_array(["user1", "user2"])
      end
    end

    context "when sync is called twice (idempotency)" do
      before do
        stub_request(:get, org_url).to_return(status: 200, body: org_response,
          headers: { "Content-Type" => "application/json" })
        stub_request(:get, users_url).with(query: hash_including(per_page: "100", page: "1")).to_return(status: 200,
          body: users_response, headers: { "Content-Type" => "application/json" })
      end

      it "does not create duplicates" do
        described_class.sync(org_name: org_name)
        expect {
          described_class.sync(org_name: org_name)
        }.to change(GithubOrg, :count).by(0).and change(GithubUser, :count).by(0)
      end
    end

    context "when org/user data changes" do
      let(:updated_org_response) do
        JSON.parse(org_response).merge("description" => "Updated description").to_json
      end
      let(:updated_users_response) do
        [
          { login: "user1", id: 1, avatar_url: "https://avatars.githubusercontent.com/u/1?v=4", type: "User" },
          { login: "user2", id: 2, avatar_url: "https://avatars.githubusercontent.com/u/2?v=4", type: "User" },
          { login: "user3", id: 3, avatar_url: "https://avatars.githubusercontent.com/u/3?v=4", type: "User" },
        ].to_json
      end

      before do
        stub_request(:get, org_url).to_return(status: 200, body: org_response,
          headers: { "Content-Type" => "application/json" })
        stub_request(:get, users_url).with(query: hash_including(per_page: "100", page: "1")).to_return(status: 200,
          body: users_response, headers: { "Content-Type" => "application/json" })
        described_class.sync(org_name: org_name)
        # Update stubs for changed data
        stub_request(:get, org_url).to_return(status: 200, body: updated_org_response,
          headers: { "Content-Type" => "application/json" })
        stub_request(:get, users_url).with(query: hash_including(per_page: "100", page: "1")).to_return(status: 200,
          body: updated_users_response, headers: { "Content-Type" => "application/json" })
      end

      it "updates org and users, adds new users" do
        expect {
          described_class.sync(org_name: org_name)
        }.to change(GithubUser, :count).by(1)
        org = GithubOrg.find_by(login: org_name)
        expect(org.description).to eq("Updated description")
        expect(org.github_users.pluck(:login)).to include("user3")
      end
    end

    context "when a user is removed from GitHub" do
      let(:users_response_one) do
        [
          { login: "user1", id: 1, avatar_url: "https://avatars.githubusercontent.com/u/1?v=4", type: "User" },
          { login: "user2", id: 2, avatar_url: "https://avatars.githubusercontent.com/u/2?v=4", type: "User" },
        ].to_json
      end
      let(:users_response_two) do
        [
          { login: "user1", id: 1, avatar_url: "https://avatars.githubusercontent.com/u/1?v=4", type: "User" },
        ].to_json
      end

      before do
        stub_request(:get, org_url).to_return(status: 200, body: org_response,
          headers: { "Content-Type" => "application/json" })
        stub_request(:get, users_url).with(query: hash_including(per_page: "100", page: "1")).to_return(status: 200,
          body: users_response_one, headers: { "Content-Type" => "application/json" })
        described_class.sync(org_name: org_name)
        stub_request(:get, users_url).with(query: hash_including(per_page: "100", page: "1")).to_return(status: 200,
          body: users_response_two, headers: { "Content-Type" => "application/json" })
      end

      it "removes users no longer in the org" do
        expect {
          described_class.sync(org_name: org_name)
        }.to change(GithubUser, :count).by(-1)
        org = GithubOrg.find_by(login: org_name)
        expect(org.github_users.pluck(:login)).to eq(["user1"])
      end
    end

    context "when the org does not exist" do
      before do
        stub_request(:get, org_url).to_return(status: 404, body: "", headers: {})
      end

      it "raises OrganizationNotFoundError" do
        expect {
          described_class.sync(org_name: org_name)
        }.to raise_error(Github::OrganizationNotFoundError)
      end
    end

    context "when the API returns an error" do
      before do
        stub_request(:get, org_url).to_return(status: 500, body: "Internal Server Error", headers: {})
      end

      it "raises a generic error" do
        expect {
          described_class.sync(org_name: org_name)
        }.to raise_error(RuntimeError, /Sync failed/)
      end
    end

    context "when rate limit is hit" do
      let(:rate_limit_headers) do
        {
          "X-RateLimit-Remaining" => "0",
          "X-RateLimit-Reset" => (Time.current + 1).to_i.to_s,
          "Content-Type" => "application/json",
        }
      end
      before do
        stub_request(:get, org_url)
          .to_return({ status: 403, body: "", headers: rate_limit_headers },
            { status: 200, body: org_response, headers: { "Content-Type" => "application/json" } })
        stub_request(:get, users_url).with(query: hash_including(per_page: "100", page: "1"))
          .to_return(status: 200, body: users_response, headers: { "Content-Type" => "application/json" })
      end
      it "retries after sleeping and succeeds" do
        expect {
          described_class.sync(org_name: org_name)
        }.to change(GithubOrg, :count).by(1).and change(GithubUser, :count).by(2)
      end
    end
  end
end
