# Which of Clippy's "start a new game" moments someone's answered (started one, or said not now), so each shows once.
class AddNewGamePromptsSeenToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :new_game_prompts_seen, :json, default: [], null: false
  end
end
