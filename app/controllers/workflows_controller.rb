class WorkflowsController < ApplicationController
  def show
    render json: StandardUnits::SUGGESTIONS
  end

  def edit
    redirect_to new_invoice_path(anchor: "billing-units")
  end

  def update
    input = params.require(:workflow).permit(:operation, :code, :name, :plural, units: [])
    workspace = current_workspace || Workspace.new
    workspace.with_lock do
      units = InvoiceUnits.new(workspace)
      settings = if input[:operation]
        units.change(input[:operation], code: input[:code], name: input[:name], plural: input[:plural])
      else
        units.selection(Array(input[:units]), name: input[:name], plural: input[:plural])
      end
      workspace = workspace! if workspace.new_record?
      workspace.update!(workflow_settings: workspace.workflow_settings.merge(settings))
    end

    respond_to do |format|
      format.json do
        result = workspace.workflow
        result["labels"] = workspace.invoice_units if input[:operation]
        render json: result
      end
      format.html { redirect_to new_invoice_path(anchor: "billing-units"), notice: "Einheiten gespeichert." }
    end
  rescue InvoiceUnits::Invalid => error
    render json: { error: error.message }, status: :unprocessable_entity
  end
end
