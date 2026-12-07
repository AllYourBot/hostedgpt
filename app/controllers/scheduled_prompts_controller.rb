class ScheduledPromptsController < ApplicationController
  before_action :set_nav_assistants, except: [:destroy, :run]
  before_action :set_scheduled_prompt, only: [:edit, :update, :destroy, :run]

  def index
    @scheduled_prompts = Current.user.scheduled_prompts.ordered.includes(:assistant)
  end

  def new
    @scheduled_prompt = Current.user.scheduled_prompts.new(assistant: @nav_assistants.first)
  end

  def create
    @scheduled_prompt = Current.user.scheduled_prompts.new(scheduled_prompt_params)

    if @scheduled_prompt.save
      redirect_to scheduled_prompts_path, notice: saved_notice, status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @scheduled_prompt.update(scheduled_prompt_params)
      redirect_to scheduled_prompts_path, notice: saved_notice, status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @scheduled_prompt.destroy!
    redirect_to scheduled_prompts_path, notice: I18n.t("app.flashes.scheduled_prompts.deleted"), status: :see_other
  end

  def run
    message = @scheduled_prompt.run!
    redirect_to conversation_messages_path(message.conversation, version: message.version), status: :see_other
  end

  private

  def set_scheduled_prompt
    @scheduled_prompt = Current.user.scheduled_prompts.find_by(id: params[:id])
    if @scheduled_prompt.nil?
      redirect_to scheduled_prompts_path, alert: I18n.t("app.flashes.scheduled_prompts.not_found"), status: :see_other
    end
  end

  def saved_notice
    return I18n.t("app.flashes.scheduled_prompts.saved") unless @scheduled_prompt.next_run_at

    I18n.t("app.flashes.scheduled_prompts.saved_with_next_run", next_run: I18n.l(@scheduled_prompt.local_next_run_at, format: :scheduled_run))
  end

  def scheduled_prompt_params
    params.require(:scheduled_prompt).permit(:assistant_id, :prompt, :schedule, :time_zone, :enabled)
  end
end
