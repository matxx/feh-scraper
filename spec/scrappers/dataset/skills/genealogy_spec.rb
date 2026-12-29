# frozen_string_literal: true

require 'scrappers/dataset'

RSpec.describe Scrappers::Dataset::Skills do
  subject(:skills) { described_class.new(dataset) }

  let(:errors) { Hash.new { |h, k| h[k] = [] } }
  let(:dataset) { instance_double(Scrappers::Dataset, errors:, feh_assets:) }
  let(:feh_assets) do
    rows = [
      { 'WikiName' => 'Fury 1', 'TagID' => 'SID_1', 'Scategory' => 'passivea' },
      { 'WikiName' => 'Fury 2', 'TagID' => 'SID_2', 'Scategory' => 'passivea', 'Required' => ['SID_1'] },
      { 'WikiName' => 'Hardy 3', 'TagID' => 'SID_3', 'Scategory' => 'passivea', 'Required' => ['SID_0'] },
    ]
    instance_double(
      Scrappers::FehAssets,
      all_skills: rows, all_skills_by_tag_id: rows.index_by { |x| x['TagID'] }, all_sacred_seal_costs: [],
    )
  end

  describe '#fill_skills_with_genealogy' do
    it 'records the prerequisites not found & fills the other skills' do
      skills.build
      skills.fill_skills_with_genealogy

      expect(errors).to eq(skills_downgrades_not_found: [['Hardy 3', 'SID_0']])
      expect(skills.all_skills_by_tag_id['SID_1']).to include(upgrade_tag_ids: Set['SID_2'])
      expect(skills.all_skills_by_tag_id['SID_2']).to include(downgrade_tag_ids: ['SID_1'])
    end
  end
end
