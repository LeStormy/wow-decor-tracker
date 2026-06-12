# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2026_06_12_143744) do
  create_table "expansions", force: :cascade do |t|
    t.string "name"
    t.string "short"
    t.string "slug"
    t.integer "position"
    t.string "lumber_name"
    t.integer "lumber_achievement_qty"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "lumber_achievement_earned", default: false, null: false
    t.index ["slug"], name: "index_expansions_on_slug"
  end

  create_table "item_reagents", force: :cascade do |t|
    t.integer "item_id", null: false
    t.integer "reagent_id", null: false
    t.integer "quantity", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["item_id"], name: "index_item_reagents_on_item_id"
    t.index ["reagent_id"], name: "index_item_reagents_on_reagent_id"
  end

  create_table "items", force: :cascade do |t|
    t.string "name"
    t.string "profession"
    t.boolean "bought", default: false, null: false
    t.integer "expansion_id", null: false
    t.string "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "blizzard_item_id"
    t.integer "ah_price_copper"
    t.datetime "ah_price_updated_at"
    t.index ["blizzard_item_id"], name: "index_items_on_blizzard_item_id"
    t.index ["expansion_id"], name: "index_items_on_expansion_id"
  end

  create_table "reagents", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "blizzard_item_id"
    t.integer "unit_price_copper"
    t.datetime "price_updated_at"
    t.index ["blizzard_item_id"], name: "index_reagents_on_blizzard_item_id"
    t.index ["name"], name: "index_reagents_on_name", unique: true
  end

  add_foreign_key "item_reagents", "items"
  add_foreign_key "item_reagents", "reagents"
  add_foreign_key "items", "expansions"
end
