# frozen_string_literal: true

# The FileStore of the anonymous login (challenges, rate limit counters) never removes expired entries by itself.
class CleanupApiLoginStoreJob < ApplicationJob
  def perform
    Rails.configuration.x.api_login_store.cleanup
  end
end
