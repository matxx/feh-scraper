# frozen_string_literal: true

require 'tmpdir'
require 'scrapers/fandom'
require 'scrapers/feh_assets'
require 'scrapers/updates'

RSpec.describe Scrapers::FehAssets do
  subject(:feh_assets) { described_class.new(fandom:, updates:, level: Logger::FATAL) }

  let(:fandom) do
    instance_double(
      Scrapers::Fandom,
      all_units_by_tag_id: { 'PID_A' => f_unit },
      all_skills_by_tag_id: { 'SID_剣' => { 'WikiName' => 'Sword', 'GroupName' => 'Sword' } },
      all_captain_skills_by_name: { 'Rallying Cry' => { 'Page' => 'Rallying Cry (Captain Skill)' } },
    )
  end
  let(:updates) { instance_double(Scrapers::Updates, remix_date: nil) }
  let(:f_unit) do
    {
      'Page' => 'Ann: Hero', 'WikiName' => 'Ann Hero', 'TagID' => 'PID_A', 'Gender' => 'Female',
      'ReleaseDate' => '2026-12-08', 'Properties' => 'ghb,duo,resplendent',
    }
  end
  let(:person) do
    {
      'id_tag' => 'PID_A', 'id_num' => 1, 'refresher' => true, 'permanent_hero' => true,
      'legendary' => { 'kind' => 1, 'element' => 5 },
      'skills' => [['SID_剣', *([nil] * 14)], *Array.new(4) { [nil] * 15 }],
    }
  end
  let(:skill) do
    {
      'id_tag' => 'SID_剣', 'name_id' => 'MSID_剣', 'category' => 0, 'prerequisites' => [nil, nil], 'exclusive' => false,
      'wep_equip' => 1,
    }
  end

  around do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
    end
  end

  before do
    stub_const('ENV', ENV.to_h.merge('FEH_ASSETS_JSON_PATH' => @dir))
    write('Common/SRPG/Person', [person, person.merge('id_tag' => 'PID_無し', 'id_num' => 0)])
    write('Common/SRPG/Skill', [skill])
    write('Common/SRPG/SkillAccessory', [])
    write('Common/SRPG/RealTimePvP/CaptainSkill', ['無し', '叱咤激励', '多情多感'].map { |id_tag| { id_tag: } })
    write('Common/SubscriptionCostume', [])
    write(
      'USEN/Message/Data',
      {
        'MPID_A' => 'Ann', 'MPID_HONOR_A' => 'Hero', 'MSID_剣' => 'Sword',
        'MID_REALTIME_PVP_SKILL_叱咤激励' => 'Rallying Cry', 'MID_REALTIME_PVP_SKILL_多情多感' => 'Tenderhearted',
      }
        .map { |key, value| { key:, value: } },
    )
  end

  def write(dir, content)
    path = File.join(@dir, 'files/assets', dir)
    FileUtils.mkdir_p(path)
    File.write(File.join(path, 'v1100a.json'), content.to_json)
  end

  it 'builds the units known by the wiki, the properties of the wiki known by the game being ignored' do
    feh_assets.scrape_everything

    expect(feh_assets.all_units.size).to eq(1)
    expect(feh_assets.all_units.first).to include(
      'Page' => 'Ann: Hero', 'Name' => 'Ann', 'Title' => 'Hero', 'Gender' => 'Female',
      'Properties' => 'ghb,mythic,refresher,story',
    )
  end

  describe 'units unknown to the wiki' do
    let(:new_unit) do
      person.merge(
        'id_tag' => 'PID_B', 'id_num' => 2, 'face_folder' => 'ch51_13_Bea_F_NewYear26', 'legendary' => nil,
        'timestamp' => '2027-02-01T07:00:00Z',
      )
    end
    let(:new_duo) do
      person.merge(
        'id_tag' => 'PID_C', 'id_num' => 3, 'face_folder' => 'ch51_14_Cat_FM_Pair', 'timestamp' => nil,
        'legendary' => { 'kind' => 2 },
      )
    end
    let(:rows) { feh_assets.all_units.index_by { |unit| unit['TagID'] } }

    def write_update(name, persons)
      File.write(File.join(@dir, "files/assets/Common/SRPG/Person/#{name}.json"), persons.to_json)
    end

    before do
      messages = {
        'MPID_A' => 'Ann', 'MPID_HONOR_A' => 'Hero', 'MPID_B' => 'Béa', 'MPID_HONOR_B' => 'Sun’s Dawn',
        'MPID_C' => 'Cat', 'MPID_HONOR_C' => 'Two/Moons',
      }
      write('USEN/Message/Data', messages.map { |key, value| { key:, value: } })
      allow(fandom).to receive(:unit_pagename_to_wikiname) { |page| page.delete(":'/") }
    end

    it 'deduces the fields of the wiki from the assets' do
      write_update('v1100d', [new_unit, new_duo])
      feh_assets.scrape_everything

      expect(rows.keys).to contain_exactly('PID_A', 'PID_B', 'PID_C')
      expect(rows['PID_B']).to include(
        'Page' => "Béa: Sun's Dawn", 'WikiName' => 'Béa Suns Dawn', 'ReleaseDate' => '2027-01-01', 'OnWiki' => false,
      )
      expect(rows['PID_B']['Properties'].split(',')).to include('special')
      # no `timestamp` nor year in its folder: as the other units of the update
      expect(rows['PID_C']).to include('WikiName' => 'Cat TwoMoons', 'ReleaseDate' => '2027-01-01')
      expect(rows['PID_C']['Properties'].split(',')).to include('special', 'duo')
      expect(feh_assets.errors[:units_not_on_wiki]).to contain_exactly('PID_B', 'PID_C')
    end

    it 'gives no release date when the update has none' do
      write_update('v1100d', [new_duo])
      feh_assets.scrape_everything

      expect(rows['PID_C']).to include('ReleaseDate' => nil)
      expect(rows['PID_C']['Properties'].split(',')).not_to include('special')
    end
  end

  it 'builds the captain skills, with their page on the wiki if any' do
    feh_assets.scrape_everything

    expect(feh_assets.all_captain_skills).to eq(
      [
        { 'TagID' => '叱咤激励', 'Name' => 'Rallying Cry', 'Page' => 'Rallying Cry (Captain Skill)' },
        { 'TagID' => '多情多感', 'Name' => 'Tenderhearted', 'Page' => nil },
      ],
    )
  end

  it 'builds the skills' do
    feh_assets.scrape_everything

    expect(feh_assets.all_skills.first).to include(
      'WikiName' => 'Sword', 'GroupName' => 'Sword', 'Scategory' => 'weapon', 'Exclusive' => '0', 'OnWiki' => true,
    )
    expect(feh_assets.all_unit_skills.first).to include(
      'UnitTagID' => 'PID_A', 'SkillTagID' => 'SID_剣', 'unlockRarity' => '1',
      'additionDate' => '2026-12-08',
    )
  end

  it 'gives the refines unknown by the wiki another WikiName than their base weapon' do
    base = skill.merge('id_tag' => 'SID_鉄の剣')
    refines = [['SID_鉄の剣_一', 1], ['SID_鉄の剣_ATK', 101], ['SID_鉄の剣_RES', 104]].map do |tag, sort_id|
      base.merge('id_tag' => tag, 'refine_base' => 'SID_鉄の剣', 'refine_sort_id' => sort_id)
    end
    write('Common/SRPG/Person', [person.merge('skills' => [['SID_鉄の剣']])])
    write('Common/SRPG/Skill', [base, *refines])
    feh_assets.scrape_everything

    expect(feh_assets.all_skills.map { |x| x['WikiName'] }).to eq(['Sword', 'Sword SKILL1', 'Sword ATK', 'Sword RES'])
    expect(feh_assets.errors).to be_empty
  end

  it 'raises when the assets are missing (instead of exporting nothing)' do
    FileUtils.rm_rf(File.join(@dir, 'files'))

    expect { feh_assets.scrape_everything }.to raise_error(/no file found/)
  end
end
