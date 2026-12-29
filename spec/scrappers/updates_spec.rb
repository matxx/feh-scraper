# frozen_string_literal: true

require 'scrappers/updates'

RSpec.describe Scrappers::Updates do
  subject(:updates) { described_class.new }

  let(:content) do
    [
      { version: '10.1', date: '2026-01-06', remixes: [{ unit: 'A: B', skills: ['X', 'Y'] }] },
      { version: '9.12', date: '2025-11-06', remixes: [{ unit: 'A: B', skills: ['X'] }],
        refines: [{ unit: 'C: D', weapon: 'Falchion' }], },
    ].to_json
  end

  before do
    allow(File).to receive(:exist?).with(described_class::FILE).and_return(true)
    allow(File).to receive(:read).and_call_original
    allow(File).to receive(:read).with(described_class::FILE).and_return(content)
  end

  it 'sorts the updates by version (not as strings)' do
    expect(updates.all_updates.map { |update| update['version'] }).to eq(['9.12', '10.1'])
  end

  it 'gives the last version released at a date' do
    expect(updates.version_for_date('2026-01-05')).to eq('9.12')
    expect(updates.version_for_date(Date.new(2026, 1, 6))).to eq('10.1')
    expect(updates.version_for_date('2025-11-05')).to be_nil
  end

  it 'gives the date of the first remix' do
    expect(updates.remix_date('A: B', 'X')).to eq('2025-11-06')
    expect(updates.remix_date('A: B', 'Y')).to eq('2026-01-06')
    expect(updates.remix_date('C: D', 'Falchion')).to be_nil
  end

  it 'finds the update of a remix' do
    expect(updates.remix_update('A: B', '2026-01-06')['version']).to eq('10.1')
    expect(updates.remix_update('C: D', '2025-11-06')).to be_nil
  end

  it 'reads GitHub without a clone of feh-data-builder' do
    uri = instance_double(URI::HTTPS, open: StringIO.new([{ version: '9.0', date: '2025-01-01' }].to_json))
    allow(File).to receive(:exist?).with(described_class::FILE).and_return(false)
    allow(URI).to receive(:parse).with(described_class::URL).and_return(uri)

    expect(updates.all_updates.pluck('version')).to eq(['9.0'])
  end
end
