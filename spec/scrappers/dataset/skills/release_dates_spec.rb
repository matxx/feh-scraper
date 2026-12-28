# frozen_string_literal: true

require 'scrappers/dataset'

RSpec.describe Scrappers::Dataset::Skills do
  subject(:skills) { described_class.new(dataset) }

  let(:errors) { Hash.new { |h, k| h[k] = [] } }
  let(:dataset) { instance_double(Scrappers::Dataset, errors:, feh_assets:, units:, updates:) }
  let(:units) { instance_double(Scrappers::Dataset::Units, unit_from_update: { id: 'PID_A' }) }
  let(:updates) { instance_double(Scrappers::Updates, all_updates: [update]) }
  let(:update) { { 'version' => '5.0', 'date' => '2020-12-08', 'refines' => [refine] } }
  let(:refine) { { 'unit' => 'Ann: Hero', 'weapon' => 'Sword' } }
  let(:feh_assets) do
    rows = [
      { 'WikiName' => 'Sword', 'Name' => 'Sword', 'TagID' => 'SID_鉄の剣', 'Scategory' => 'weapon' },
      {
        'WikiName' => 'Sword SKILL1', 'Name' => 'Sword', 'TagID' => 'SID_鉄の剣_一', 'Scategory' => 'weapon',
        'RefineBase' => 'SID_鉄の剣', 'RefinePath' => 'skill1',
      },
    ]
    instance_double(
      Scrappers::FehAssets,
      all_skills: rows, all_skills_by_tag_id: rows.index_by { |x| x['TagID'] }, all_sacred_seal_costs: [],
      all_unit_skills_by_unit_tag_id: { 'PID_A' => [{ 'SkillTagID' => 'SID_鉄の剣' }] },
    )
  end
  let(:dated) { { release_date: '2020-12-08', version: '5.0', release_date_verified: 'manually' } }

  before do
    skills.build
    skills.fill_skills_with_base_id
  end

  describe '#fill_skills_with_updates' do
    it 'only gives the date of the update to the refines of a refined weapon' do
      skills.fill_skills_with_updates

      expect(skills.all_skills_by_tag_id['SID_鉄の剣_一']).to include(dated)
      expect(skills.all_skills_by_tag_id['SID_鉄の剣']).not_to include(:release_date, :release_date_verified)
    end

    it 'gives the date of the update to a new weapon & its refines' do
      refine['new'] = true
      skills.fill_skills_with_updates

      expect(skills.all_skills_by_tag_id['SID_鉄の剣_一']).to include(dated)
      expect(skills.all_skills_by_tag_id['SID_鉄の剣']).to include(dated)
    end

    context 'with an inheritable skill' do
      let(:update) { { 'version' => '5.0', 'date' => '2020-12-08', 'inheritables' => [row] } }
      let(:row) { { 'skill' => 'Sword' } }

      it 'only gives the date of the update to the refines of a refined weapon' do
        skills.fill_skills_with_updates

        expect(skills.all_skills_by_tag_id['SID_鉄の剣_一']).to include(dated)
        expect(skills.all_skills_by_tag_id['SID_鉄の剣']).not_to include(:release_date)
      end

      it 'gives the date of the update to a new skill & its refines' do
        row['new'] = true
        skills.fill_skills_with_updates

        expect(skills.all_skills).to all(include(dated))
      end

      it 'records the skills not found' do
        row['skill'] = 'Unknown'
        skills.fill_skills_with_updates

        expect(errors).to eq(update_without_skill: [['5.0', nil, 'Unknown']])
      end
    end
  end
end
