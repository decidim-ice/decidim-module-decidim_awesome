# frozen_string_literal: true

module Decidim
  module DecidimAwesome
    module Admin
      class FollowUpQuestionnairesInbox
        include Decidim::TranslatableAttributes

        def initialize(organization)
          @organization = organization
        end

        def follow_up_questionnaires
          @follow_up_questionnaires ||= FollowUpQuestionnaire.where(organization:).visible
        end

        def follow_up_questionnaires_by_questionnaire
          @follow_up_questionnaires_by_questionnaire ||= follow_up_questionnaires.index_by(&:decidim_questionnaire_id)
        end

        def respondents
          Decidim::Forms::Response.from(first_responses, :decidim_forms_responses)
                                  .order(created_at: :desc, id: :desc)
        end

        def new_counts
          @new_counts ||= respondents.unscope(:order).with_follow_up_status("new").group(:decidim_questionnaire_id).count
        end

        def status_names
          @status_names ||= FollowUpQuestionnaireStatus.where(follow_up_questionnaire: follow_up_questionnaires)
                                                       .map { |status| translated_attribute(status.name, organization) }
                                                       .compact_blank
                                                       .uniq
                                                       .sort
        end

        private

        attr_reader :organization

        def first_responses
          columns = <<~SQL.squish
            DISTINCT ON (decidim_forms_responses.decidim_questionnaire_id, decidim_forms_responses.session_token)
            decidim_forms_responses.*
          SQL
          order = <<~SQL.squish
            decidim_forms_responses.decidim_questionnaire_id,
            decidim_forms_responses.session_token,
            decidim_forms_responses.created_at ASC,
            decidim_forms_responses.id ASC
          SQL

          Decidim::Forms::Response.where(decidim_questionnaire_id: follow_up_questionnaires.select(:decidim_questionnaire_id))
                                  .select(columns)
                                  .reorder(Arel.sql(order))
        end
      end
    end
  end
end
