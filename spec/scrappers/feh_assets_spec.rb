# frozen_string_literal: true

require 'tmpdir'
require 'scrappers/fandom'
require 'scrappers/feh_assets'
require 'scrappers/updates'

RSpec.describe Scrappers::FehAssets do
  subject(:feh_assets) { described_class.new(fandom:, updates:, level: Logger::FATAL) }

  let(:fandom) do
    instance_double(
      Scrappers::Fandom,
      all_units_by_tag_id: { 'PID_A' => f_unit },
      all_units_by_int_id: { '1' => f_unit },
      all_skills_by_tag_id: { 'SID_剣' => { 'WikiName' => 'Sword', 'GroupName' => 'Sword', 'Icon' => 'Sword.png' } },
    )
  end
  let(:updates) { instance_double(Scrappers::Updates, remix_date: nil) }
  let(:f_unit) do
    {
      'Page' => 'Ann: Hero', 'WikiName' => 'Ann Hero', 'TagID' => 'PID_A', 'IntID' => '1', 'Gender' => 'Female',
      'Origin' => 'Game', 'ReleaseDate' => '2026-12-08', 'Properties' => 'ghb,duo,resplendent',
    }
  end
  let(:person) do
    stats = { 'hp' => 17, 'atk' => 7, 'spd' => 10, 'def' => 8, 'res' => 2 }
    {
      'id_tag' => 'PID_A', 'id_num' => 1, 'version_num' => 1100, 'series' => 16, 'sort_value' => 200,
      'origins' => 0b10000000000000001,
      'weapon_type' => 0, 'move_type' => 1, 'refresher' => true, 'permanent_hero' => true,
      'legendary' => { 'kind' => 1, 'element' => 5, 'bst' => 0, 'ae_extra' => true, 'ae_reinforcement' => false },
      'dragonflowers' => { 'max_count' => 5 }, 'base_stats' => stats, 'growth_rates' => stats,
      'base_vector_id' => 83,
      'skills' => [['SID_剣', *([nil] * 14)], *Array.new(4) { [nil] * 15 }],
    }
  end
  let(:skill) do
    {
      'id_tag' => 'SID_剣', 'name_id' => 'MSID_剣', 'desc_id' => 'MSID_H_剣', 'category' => 0, 'range' => 1,
      'icon_id' => 1,
      'prerequisites' => [nil, nil], 'exclusive' => false, 'sp_cost' => 50, 'mov_equip' => 15, 'wep_equip' => 1,
      'might' => 6, 'mov_effective' => 2, 'wep_effective' => 0b111100000000000000000000,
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
    write('Common/SRPG/WeaponRefine', [])
    write('Common/SRPG/SkillAccessory', [])
    write('Common/SubscriptionCostume', [])
    write(
      'USEN/Message/Data',
      { 'MPID_A' => 'Ann', 'MPID_HONOR_A' => 'Hero', 'MSID_剣' => 'Sword', 'MSID_H_剣' => "Line 1\nline 2.\n\n【K】\nDef." }
        .map { |key, value| { key:, value: } },
    )
  end

  def write(dir, content)
    path = File.join(@dir, 'files/assets', dir)
    FileUtils.mkdir_p(path)
    File.write(File.join(path, 'v1100a.json'), content.to_json)
  end

  it 'builds the units known by the wiki, the properties of the wiki known by the game being ignored' do
    feh_assets.scrap_everything

    expect(feh_assets.all_units.size).to eq(1)
    expect(feh_assets.all_units.first).to include(
      'Page' => 'Ann: Hero', 'Name' => 'Ann', 'Title' => 'Hero', 'Gender' => 'Female',
      'WeaponType' => 'Red Sword', 'MoveType' => 'Armored', 'Book' => 11, 'MaxDragonflowers' => 5,
      'Properties' => 'ghb,mythic,refresher,story',
    )
    expect(feh_assets.all_unit_stats.first).to include('Lv1HP5' => '18', 'HPGR3' => '17', 'BVID' => 83)
    expect(feh_assets.all_mythic_heroes_by_tag_id['PID_A']).to include(
      'MythicEffect' => 'Light', 'MythicEffect2' => 'Light', 'MythicEffect3' => 'None',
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
        'legendary' => { 'kind' => 2, 'bst' => 225 },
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
      feh_assets.scrap_everything

      expect(rows.keys).to contain_exactly('PID_A', 'PID_B', 'PID_C')
      expect(rows['PID_B']).to include(
        'Page' => "Béa: Sun's Dawn", 'WikiName' => 'Béa Suns Dawn', 'Gender' => 'F',
        # all its games, the main one first
        'Origin' => "Fire Emblem: Fortune's Weave,Fire Emblem Heroes",
        'ReleaseDate' => '2027-01-01', 'Version' => '11.0',
      )
      expect(rows['PID_B']['Properties'].split(',')).to include('special')
      # no `timestamp` nor year in its folder: as the other units of the update
      expect(rows['PID_C']).to include(
        'WikiName' => 'Cat TwoMoons', 'Gender' => 'FM', 'ReleaseDate' => '2027-01-01',
      )
      expect(rows['PID_C']['Properties'].split(',')).to include('special', 'duo')
      expect(feh_assets.errors[:units_not_on_wiki]).to contain_exactly('PID_B', 'PID_C')
    end

    it 'gives no release date when the update has none' do
      write_update('v1100d', [new_duo])
      feh_assets.scrap_everything

      expect(rows['PID_C']).to include('ReleaseDate' => nil, 'Version' => '11.0')
      expect(rows['PID_C']['Properties'].split(',')).not_to include('special')
    end
  end

  it 'builds the skills' do
    feh_assets.scrap_everything

    expect(feh_assets.all_skills.first).to include(
      'WikiName' => 'Sword', 'Icon' => 'Sword.png', 'IconID' => 1, 'CanUseWeapon' => 'Red Sword',
      'WeaponEffectiveness' => 'beast,armored',
      'Description' => 'Line 1 line 2.<br><br>【K】<br>Def.',
    )
    expect(feh_assets.all_unit_skills.first).to include(
      'UnitTagID' => 'PID_A', 'SkillTagID' => 'SID_剣', 'defaultRarity' => '1', 'unlockRarity' => '1',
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
    feh_assets.scrap_everything

    expect(feh_assets.all_skills.map { |x| x['WikiName'] }).to eq(['Sword', 'Sword SKILL1', 'Sword ATK', 'Sword RES'])
    expect(feh_assets.errors).to be_empty
  end

  it 'raises when the assets are missing (instead of exporting nothing)' do
    FileUtils.rm_rf(File.join(@dir, 'files'))

    expect { feh_assets.scrap_everything }.to raise_error(/no file found/)
  end

  it 'keeps the line breaks around the lines framing a style in the descriptions' do
    write(
      'USEN/Message/Data',
      [{
        key: 'MSID_H_剣',
        value: "$aUnit can use the\nfollowing【Style】:\n――― Wind Sword Style ―――\nUnit can attack\nfoes.\n\n" \
               "Once per\nturn.\n――――――――――\nGrants\nAtk+5.\n\n【Style】\nChange\nStyle.",
      }],
    )
    feh_assets.scrap_everything

    expect(feh_assets.all_skills.first['Description']).to eq(
      'Unit can use the following【Style】:<br>――― Wind Sword Style ―――<br>Unit can attack foes.<br><br>' \
      'Once per turn.<br>――――――――――<br>Grants Atk+5.<br><br>【Style】<br>Change Style.',
    )
  end

  it 'keeps the line breaks of the lists in the descriptions' do
    write(
      'USEN/Message/Data',
      [{
        key: 'MSID_H_剣',
        value: "If both conditions\nare met:\n  - Unit's Special is\n    ready.\n  - Foe initiates\ncombat.\n" \
               "(Once per\ncombat.)\n\nInflicts Atk-X (X = 16,\n- foe's max Special count × 2).\n(Does not stack.)",
      }],
    )
    feh_assets.scrap_everything

    expect(feh_assets.all_skills.first['Description']).to eq(
      "If both conditions are met:<br>- Unit's Special is ready.<br>- Foe initiates combat.<br>(Once per combat.)" \
      "<br><br>Inflicts Atk-X (X = 16, - foe's max Special count × 2). (Does not stack.)",
    )
  end

  it 'does not add spaces around the keywords when a line is wrapped there' do
    write(
      'USEN/Message/Data',
      [{
        key: 'MSID_H_剣',
        value: "$aGrants\n【Dodge】,\n【Bulwark】\nto unit\nand【Canto】\n(once).\n\n【Dodge】\nIf\n【Canto】\nis active.",
      }],
    )
    feh_assets.scrap_everything

    expect(feh_assets.all_skills.first['Description']).to eq(
      'Grants【Dodge】,【Bulwark】to unit and【Canto】(once).<br><br>【Dodge】<br>If【Canto】is active.',
    )
  end

  it 'keeps the line breaks after the first sentences of a paragraph & before the effects in the descriptions' do
    write(
      'USEN/Message/Data',
      [{
        key: 'MSID_H_剣',
        value: "Grants Res+5.\nInflicts Atk-3. (Max 8.)\nIf unit\ninitiates combat, grants Atk+1.\nGrants\nSpd+1.\n" \
               "Effect:【K】\n\nUnit can move. (That turn only.\nDoes not stack.)\n\n【K】\nGrants Def+1.\nGrants\nRes+1.",
      }],
    )
    feh_assets.scrap_everything

    expect(feh_assets.all_skills.first['Description']).to eq(
      'Grants Res+5.<br>Inflicts Atk-3. (Max 8.)<br>If unit initiates combat, grants Atk+1. Grants Spd+1.' \
      '<br>Effect:【K】<br><br>Unit can move. (That turn only. Does not stack.)' \
      '<br><br>【K】<br>Grants Def+1.<br>Grants Res+1.',
    )
  end

  it 'keeps the line break after a short line & joins the stats without spaces in the descriptions' do
    write(
      'USEN/Message/Data',
      [{
        key: 'MSID_H_剣',
        value: "Grants bonus to unit's Atk/Spd/\nDef/Res during combat (min 1,\nmax 2).\n(For 1 turn.)",
      }],
    )
    feh_assets.scrap_everything

    expect(feh_assets.all_skills.first['Description']).to eq(
      "Grants bonus to unit's Atk/Spd/Def/Res during combat (min 1, max 2).<br>(For 1 turn.)",
    )
  end

  it 'handles the notes & the wrapped stats inside the items of a list in the descriptions' do
    write(
      'USEN/Message/Data',
      [{
        key: 'MSID_H_剣',
        value: "Grants the following effects to unit:\n  - Grants Atk/Spd/\n    Def/Res+5. (Does not stack.)\n  " \
               "- Inflicts Atk-X on foe (X = count, max 4)\n- foe's count.",
      }],
    )
    feh_assets.scrap_everything

    expect(feh_assets.all_skills.first['Description']).to eq(
      'Grants the following effects to unit:<br>- Grants Atk/Spd/Def/Res+5. (Does not stack.)' \
      "<br>- Inflicts Atk-X on foe (X = count, max 4) - foe's count.",
    )
  end
end
