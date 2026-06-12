class ItemsController < ApplicationController
  def toggle
    @item = Item.find(params[:id])
    @item.toggle_bought!
    @expansion = @item.expansion

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to expansion_path(@expansion) }
    end
  end
end
