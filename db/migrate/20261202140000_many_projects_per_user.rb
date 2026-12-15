# Someone can have more than one project now, and every project's approved hours add up to one balance they spend in
# the shop. So the console they're working towards (prize, colour, extras), their orders and their asks for another
# seller are theirs rather than a project's; which project they're looking at is theirs too (current_project_id);
# and each streak day keeps how long went on each project (project_seconds), so a project's hours are only its own.
class ManyProjectsPerUser < ActiveRecord::Migration[8.1]
  def up
    remove_index :projects, :user_id
    add_index :projects, :user_id

    add_column :users, :current_project_id, :bigint
    add_column :users, :prize, :string
    add_column :users, :prize_color, :string
    add_column :users, :prize_options, :json, default: {}, null: false
    execute <<~SQL
      UPDATE users SET current_project_id = projects.id, prize = projects.prize, prize_color = projects.prize_color,
                       prize_options = projects.prize_options
      FROM projects WHERE projects.user_id = users.id
    SQL
    change_column_null :projects, :prize, true

    add_reference :orders, :user, foreign_key: true
    execute "UPDATE orders SET user_id = projects.user_id FROM projects WHERE projects.id = orders.project_id"
    change_column_null :orders, :user_id, false
    change_column_null :orders, :project_id, true
    remove_index :orders, %i[project_id prize]
    add_index :orders, %i[user_id prize], unique: true

    add_reference :seller_requests, :user, foreign_key: true
    execute "UPDATE seller_requests SET user_id = projects.user_id FROM projects WHERE projects.id = seller_requests.project_id"
    change_column_null :seller_requests, :user_id, false
    change_column_null :seller_requests, :project_id, true
    add_index :seller_requests, %i[user_id prize]

    add_column :streak_activities, :project_seconds, :json, default: {}, null: false
    execute <<~SQL
      UPDATE streak_activities SET project_seconds = json_build_object(projects.id::text, streak_activities.coded_seconds)
      FROM projects WHERE projects.user_id = streak_activities.user_id AND streak_activities.coded_seconds > 0
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "people may have more than one project by now"
  end
end
