# frozen_string_literal: true

require 'scrapers/dataset'

RSpec.describe Scrapers::Dataset::Skills do
  subject(:skills) { described_class.new(dataset) }

  let(:dataset) { instance_double(Scrapers::Dataset, units:) }
  let(:units) { instance_double(Scrapers::Dataset::Units, relevant_units: [emblem, duo, other]) }
  let(:duo) { { id: 'PID_A', properties: ['duo', 'special'] } }
  let(:emblem) { { id: 'PID_B', properties: ['emblem'] } }
  let(:other) { { id: 'PID_C', properties: ['legendary'] } }

  it 'gives a skill to the duo, harmonized & emblem heroes' do
    expect(skills.send(:custom_skills)).to eq([['DUO_PID_A', duo], ['EMBLEM_PID_B', emblem]])
  end
end
