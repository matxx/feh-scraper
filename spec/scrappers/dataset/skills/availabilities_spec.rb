# frozen_string_literal: true

require 'scrappers/dataset'

RSpec.describe Scrappers::Dataset::Skills do
  subject(:skills) { described_class.new(dataset) }

  let(:owner) { { 'UnitTagID' => 'PID_A', 'SkillTagID' => 'SID_剣', 'unlockRarity' => '4' } }
  let(:unit) { { id: 'PID_A', is_in: { heroic_grails: true }, lowest_rarity: { heroic_grails: 4 } } }
  let(:dataset) do
    # the skills have the same name, as some weapons of the game
    rows = [
      { 'TagID' => 'SID_剣', 'WikiName' => 'Sword', 'Name' => 'Sword' },
      { 'TagID' => 'SID_剣_一', 'WikiName' => 'Sword', 'Name' => 'Sword', 'RefineBase' => 'SID_剣' },
      { 'TagID' => 'SID_書', 'WikiName' => 'Sword', 'Name' => 'Sword' },
    ]
    instance_double(
      Scrappers::Dataset,
      errors: Hash.new { |h, k| h[k] = [] },
      units: instance_double(Scrappers::Dataset::Units, all_units_by_id: { 'PID_A' => unit }),
      feh_assets: instance_double(
        Scrappers::FehAssets,
        all_skills: rows, all_skills_by_tag_id: rows.index_by { |x| x['TagID'] }, all_sacred_seal_costs: [],
        all_unit_skills_by_skill_tag_id: { 'SID_剣' => [owner] },
      ),
    )
  end

  it 'gives the owners of a weapon to its refines, but not to the other skills with the same name' do
    skills.build
    skills.fill_skills_with_base_id
    skills.fill_skills_with_availabilities

    expect(skills.all_skills.map { |skill| skill[:owner_details] }).to eq([[owner], [owner], nil])
    expect(skills.all_skills.map { |skill| skill[:is_in][:heroic_grails] }).to eq([true, true, false])
  end
end
