# frozen_string_literal: true

require 'scrappers/dataset'

RSpec.describe Scrappers::Dataset::Units do
  subject(:units) { described_class.new(dataset) }

  let(:dataset) { instance_double(Scrappers::Dataset, errors: {}, constants: {}, pages:) }
  let(:pages) do
    instance_double(
      Scrappers::Pages,
      all_versions: [
        { date: Date.new(2026, 12, 7), version_short: '11.0' },
        { date: Date.new(2026, 11, 7), version_short: '10.12' },
      ],
    )
  end
  let(:dated) { { wikiname: 'Ann Hero', version: '10.12', release_date: Date.new(2027, 1, 1) } }
  let(:undated) { { wikiname: 'Bob Hero', version: '11.0' } }

  before { allow(units).to receive(:all_units).and_return([undated, dated]) }

  it 'fixes the versions of the dated units & keeps the ones of the units without a release date' do
    units.fix_units_versions

    expect([undated, dated].pluck(:version)).to eq(['11.0', '11.0'])
  end
end
