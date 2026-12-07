# frozen_string_literal: true

require 'rails_helper'

describe EmailValidator do
  let(:model_class) do
    Class.new do
      include ActiveModel::Model

      def self.name
        'EmailValidatorTestModel'
      end

      attr_accessor :email

      validates :email, email: true
    end
  end

  let(:dns) { instance_double(Resolv::DNS, 'timeouts=': nil) }
  let(:records) { {} }
  let(:dns_check) { true }

  before do
    allow(Rails.configuration.x).to receive(:email_dns_check).and_return(dns_check)
    allow(Resolv::DNS).to receive(:open).and_yield(dns)
    allow(dns).to receive(:getresources) { |_domain, type| records.fetch(type, []) }
  end

  def errors_for(email)
    model = model_class.new(email:)
    model.valid?
    model.errors
  end

  def mx(exchange)
    Resolv::DNS::Resource::IN::MX.new(10, Resolv::DNS::Name.create(exchange))
  end

  it 'accepts blank values' do
    expect(errors_for('')).to be_empty
  end

  it 'does not check dns for invalid format' do
    expect(errors_for('foo@bar').details).to eq(email: [{ error: :invalid }])
    expect(Resolv::DNS).not_to have_received(:open)
  end

  context 'with mx record' do
    let(:records) { { Resolv::DNS::Resource::IN::MX => [mx('mail.bar.de')] } }

    it 'accepts the domain' do
      expect(errors_for('foo@bar.de')).to be_empty
      expect(dns).to have_received(:getresources).with('bar.de', Resolv::DNS::Resource::IN::MX)
    end
  end

  context 'with null mx record' do
    let(:records) do
      { Resolv::DNS::Resource::IN::MX => [mx('.')],
        Resolv::DNS::Resource::IN::A => [Resolv::DNS::Resource::IN::A.new('1.2.3.4')] }
    end

    it 'rejects the domain' do
      expect(errors_for('foo@bar.de').details)
        .to eq(email: [{ error: :email_domain_without_mail }])
    end
  end

  context 'with only an a record' do
    let(:records) { { Resolv::DNS::Resource::IN::A => [Resolv::DNS::Resource::IN::A.new('1.2.3.4')] } }

    it 'accepts the domain' do
      expect(errors_for('foo@bar.de')).to be_empty
    end
  end

  context 'with only an aaaa record' do
    let(:records) { { Resolv::DNS::Resource::IN::AAAA => [Resolv::DNS::Resource::IN::AAAA.new('::1')] } }

    it 'accepts the domain' do
      expect(errors_for('foo@bar.de')).to be_empty
    end
  end

  context 'without dns check' do
    let(:dns_check) { false }

    it 'checks only the format' do
      expect(errors_for('foo@bar.de')).to be_empty
      expect(errors_for('foo.bar+baz@sub.bar-baz.de')).to be_empty

      ['foo', 'foo@', '@bar.de', 'foo@bar', 'foo bar@bar.de', 'foo@bar..de', 'foo@@bar.de'].each do |email|
        expect(errors_for(email).details).to eq(email: [{ error: :invalid }]), email
      end
      expect(Resolv::DNS).not_to have_received(:open)
    end
  end

  context 'without records' do
    it 'rejects the domain with message' do
      errors = errors_for('foo@bar.de')
      expect(errors.full_messages).to eq ['Email hat eine Domain, die keine E-Mails annimmt']
    end
  end
end
