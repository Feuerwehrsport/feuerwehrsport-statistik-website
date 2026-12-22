# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CleanupApiLoginStoreJob do
  let(:cache_dir) { Pathname.new(Dir.mktmpdir) }
  let(:store) { ActiveSupport::Cache::FileStore.new(cache_dir) }

  before { allow(Rails.configuration.x).to receive(:api_login_store).and_return(store) }

  after { FileUtils.rm_rf(cache_dir) }

  it 'removes expired entries and keeps valid ones' do
    store.write('expired', 1, expires_in: 10.minutes)
    store.write('valid', 2, expires_in: 1.hour)

    travel_to(30.minutes.from_now) do
      described_class.perform_now

      expect(Dir.glob(cache_dir.join('**/*')).count { |path| File.file?(path) }).to eq 1
      expect(store.read('valid')).to eq 2
    end
  end
end
