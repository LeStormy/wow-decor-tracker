class Reagent < ApplicationRecord
  has_many :item_reagents, dependent: :destroy
  has_many :items, through: :item_reagents

  validates :name, presence: true, uniqueness: true
end
