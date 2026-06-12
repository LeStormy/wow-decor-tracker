class ExpansionsController < ApplicationController
  def index
    @expansions = Expansion.chronological
  end

  def toggle_achievement
    @expansion = Expansion.find_by!(slug: params[:id])
    @expansion.update!(lumber_achievement_earned: !@expansion.lumber_achievement_earned)
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to expansion_path(@expansion) }
    end
  end

  def show
    @expansion = Expansion.find_by!(slug: params[:id])
    @profession = params[:profession].presence
    items = @expansion.items.ordered
    items = items.where(profession: @profession) if @profession
    @items = items.includes(item_reagents: :reagent)
    @professions = @expansion.items.distinct.order(:profession).pluck(:profession)
  end
end
