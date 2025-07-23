class AddUniqueIndexToGithubUsersOnSourceUserIdAndOrgId < ActiveRecord::Migration[7.1]
  def change
    # Remove the old unique index if it exists
    remove_index :github_users, name: "index_github_users_on_source_user_id", if_exists: true

    # Add the new composite unique index
    add_index :github_users, [:source_user_id, :github_org_id], unique: true, name: "index_github_users_on_source_user_id_and_org_id"
  end
end
