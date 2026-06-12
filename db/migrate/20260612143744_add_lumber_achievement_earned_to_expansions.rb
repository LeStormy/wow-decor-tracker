class AddLumberAchievementEarnedToExpansions < ActiveRecord::Migration[8.0]
  def change
    add_column :expansions, :lumber_achievement_earned, :boolean, null: false, default: false
  end
end
