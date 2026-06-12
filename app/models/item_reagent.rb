class ItemReagent < ApplicationRecord
  belongs_to :item
  belongs_to :reagent
end
