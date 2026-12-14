# frozen_string_literal: true

module Decidim
  module DecidimAwesome
    module HasFollowUpQuestionnaireInbox
      extend ActiveSupport::Concern

      RESPONDENT_MESSAGES = <<~SQL.squish
        FROM decidim_awesome_follow_up_questionnaire_messages
        INNER JOIN decidim_awesome_follow_up_questionnaires respondent_follow_ups
          ON respondent_follow_ups.id = decidim_awesome_follow_up_questionnaire_messages.follow_up_questionnaire_id
        WHERE respondent_follow_ups.decidim_questionnaire_id = decidim_forms_responses.decidim_questionnaire_id
          AND (
            (decidim_forms_responses.decidim_user_id IS NOT NULL
              AND decidim_awesome_follow_up_questionnaire_messages.decidim_user_id = decidim_forms_responses.decidim_user_id)
            OR (decidim_forms_responses.decidim_user_id IS NULL
              AND decidim_awesome_follow_up_questionnaire_messages.decidim_user_id IS NULL
              AND decidim_awesome_follow_up_questionnaire_messages.session_token = decidim_forms_responses.session_token)
          )
      SQL

      HAS_FOLLOW_UP_MESSAGES = "EXISTS (SELECT 1 #{RESPONDENT_MESSAGES})".freeze

      LATEST_FOLLOW_UP_STATUS_ID = <<~SQL.squish
        SELECT decidim_awesome_follow_up_questionnaire_messages.status_id
        #{RESPONDENT_MESSAGES}
        ORDER BY decidim_awesome_follow_up_questionnaire_messages.created_at DESC, decidim_awesome_follow_up_questionnaire_messages.id DESC
        LIMIT 1
      SQL

      included do
        scope :with_follow_up_status, lambda { |value|
          case value.to_s
          when "new"
            where.not(HAS_FOLLOW_UP_MESSAGES)
          when "followed_up"
            where(HAS_FOLLOW_UP_MESSAGES)
          else
            where("(#{LATEST_FOLLOW_UP_STATUS_ID}) IN (?)", follow_up_status_ids_named(value.to_s))
          end
        }

        ransacker :respondent_name do
          Arel.sql(follow_up_responder_value_sql(:responder_name_field, :name))
        end

        ransacker :respondent_email do
          Arel.sql(follow_up_responder_value_sql(:responder_email_field, :email))
        end
      end

      class_methods do
        def ransackable_attributes(_auth_object = nil)
          %w(decidim_questionnaire_id respondent_name respondent_email)
        end

        def ransackable_associations(_auth_object = nil)
          []
        end

        def ransackable_scopes(_auth_object = nil)
          [:with_follow_up_status]
        end

        def follow_up_status_ids_named(name)
          follow_ups = FollowUpQuestionnaire.where(decidim_questionnaire_id: unscope(:order).select(:decidim_questionnaire_id))

          FollowUpQuestionnaireStatus.includes(follow_up_questionnaire: :organization)
                                     .where(follow_up_questionnaire: follow_ups)
                                     .select { |status| status.translated_attribute(status.name, status.follow_up_questionnaire.organization) == name }
                                     .map(&:id)
        end

        def follow_up_responder_value_sql(field, user_column)
          <<~SQL.squish
            COALESCE(
              NULLIF((
                SELECT responder_responses.body
                FROM decidim_forms_responses responder_responses
                INNER JOIN decidim_awesome_follow_up_questionnaires responder_follow_ups
                  ON responder_follow_ups.decidim_questionnaire_id = responder_responses.decidim_questionnaire_id
                WHERE responder_responses.decidim_questionnaire_id = decidim_forms_responses.decidim_questionnaire_id
                  AND responder_responses.session_token = decidim_forms_responses.session_token
                  AND responder_responses.decidim_question_id::text = responder_follow_ups.#{field}
                ORDER BY responder_responses.id DESC
                LIMIT 1
              ), ''),
              (SELECT decidim_users.#{user_column} FROM decidim_users WHERE decidim_users.id = decidim_forms_responses.decidim_user_id)
            )
          SQL
        end
      end
    end
  end
end
