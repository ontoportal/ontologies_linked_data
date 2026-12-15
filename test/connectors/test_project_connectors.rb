require_relative "../test_case"

class TestProjectConnectors < LinkedData::TestCase
  DATA_DIR = File.expand_path("../data/connectors", __dir__)
  CORDIS_SEARCH_URL = "https://cordis.europa.eu/search"
  ANR_FRANCE2030_URL = "https://dataanr.opendatasoft.com/api/explore/v2.1/catalog/datasets/ods_france2030-projets/records"
  ANR_AAPG_URL = "https://dataanr.opendatasoft.com/api/explore/v2.1/catalog/datasets/aapg-projets/records"

  def teardown
    WebMock.reset!
  end

  def test_cordis_project_by_id
    stub_request(:get, CORDIS_SEARCH_URL).with(query: hash_including(q: "contenttype='project' AND id='101058785'"))
      .to_return(status: 200, body: fixture("cordis_project.xml"), headers: { "Content-Type" => "application/xml" })

    response = connector("CORDIS").fetch_projects(id: "101058785")

    assert_equal 1, response[:totalCount]
    project = response[:collection].first
    assert_equal "FAIR-EASE", project.acronym
    assert_equal "FAIR EArth Sciences & Environment services", project.name
    assert_equal "101058785", project.grant_number
    assert_equal "https://doi.org/10.3030/101058785", project.homePage
    assert_equal Date.new(2022, 9, 1), project.start_date.to_date
    assert_equal Date.new(2025, 8, 31), project.end_date.to_date
    assert_includes project.keywords, "Virtual Research Environment"
    assert_equal "CENTRE NATIONAL DE LA RECHERCHE SCIENTIFIQUE CNRS", project.organization.name
    assert_equal "http://www.cnrs.fr", project.organization.homepage
    assert_equal "CORDIS", project.source
    assert_equal "FundedProject", project.projectType
    assert_nil project.funder
  end

  def test_cordis_project_id_must_be_a_number
    error = assert_raises(Connectors::ConnectorError) { connector("CORDIS").fetch_projects(id: "101058785' OR '1'='1") }
    assert_match(/must be a number/, error.message)
  end

  def test_cordis_keywords_separated_by_semicolons
    xml = fixture("cordis_project.xml").sub(%r{<keywords>.*</keywords>}, "<keywords>Phononic Crystals; Acoustic Metamaterials;; Leaky Waves, Ultrasound</keywords>")
    stub_request(:get, CORDIS_SEARCH_URL).with(query: hash_including(q: "contenttype='project' AND id='101058785'"))
      .to_return(status: 200, body: xml, headers: { "Content-Type" => "application/xml" })

    project = connector("CORDIS").fetch_projects(id: "101058785")[:collection].first

    assert_equal ["Phononic Crystals", "Acoustic Metamaterials", "Leaky Waves", "Ultrasound"], project.keywords
  end

  def test_cordis_search_by_acronym
    # wildcards don't match anymore in CORDIS, the acronym is searched as is
    search = stub_request(:get, CORDIS_SEARCH_URL)
               .with(query: hash_including(q: "contenttype='project' AND acronym='EMSO'", format: "xml"))
               .to_return(status: 200, body: fixture("cordis_search.xml"), headers: { "Content-Type" => "application/xml" })

    response = connector("CORDIS").fetch_projects(acronym: "EMSO")

    assert_requested search
    assert_equal %w[EMSO-LINK EMSO-EVOLVE], response[:collection].map(&:acronym)
    assert response[:collection].all? { |p| p.source == "CORDIS" }
  end

  def test_cordis_search_without_results
    stub_request(:get, CORDIS_SEARCH_URL).with(query: hash_including({}))
      .to_return(status: 200, body: fixture("cordis_search_empty.xml"), headers: { "Content-Type" => "application/xml" })

    assert_raises(Connectors::ProjectNotFoundError) { connector("CORDIS").fetch_projects(acronym: "NOTHING") }
  end

  def test_search_terms_are_sanitized
    search = stub_request(:get, CORDIS_SEARCH_URL)
               .with(query: hash_including(q: "contenttype='project' AND acronym='EMSO'"))
               .to_return(status: 200, body: fixture("cordis_search.xml"), headers: { "Content-Type" => "application/xml" })

    connector("CORDIS").fetch_projects(acronym: %q( EM'S"O ))

    assert_requested search
  end

  def test_search_term_too_short
    assert_raises(Connectors::ConnectorError) { connector("CORDIS").fetch_projects(acronym: "EM") }
    assert_raises(Connectors::ConnectorError) { connector("ANR_FRANCE2030").fetch_projects(acronym: "OC") }
  end

  def test_anr_france2030_search_by_acronym
    stub_request(:get, ANR_FRANCE2030_URL)
      .with(query: hash_including(where: "acronyme LIKE '*OCEANOMICS*'"))
      .to_return(status: 200, body: fixture("anr_france2030.json"), headers: { "Content-Type" => "application/json" })

    project = connector("ANR_FRANCE2030").fetch_projects(acronym: "OCEANOMICS")[:collection].first

    assert_equal "OCEANOMICS", project.acronym
    assert_equal "Biotechnologies et bioressources pour la valorisation des écosystèmes marins planctoniques", project.name
    assert project.description.start_with?("Le programme OCEANOMICS")
    assert_equal "https://anr.fr/ProjetIA-11-BTBR-0008", project.homePage
    assert_equal "11-BTBR-0008", project.grant_number
    assert_equal Date.new(2012, 9, 1), project.start_date.to_date
    assert_equal "ANR_FRANCE2030", project.source
  end

  def test_anr_aapg_search_by_id
    stub_request(:get, ANR_AAPG_URL)
      .with(query: hash_including(where: "code_projet_anr = 'ANR-23-CE16-0005'"))
      .to_return(status: 200, body: fixture("anr_aapg.json"), headers: { "Content-Type" => "application/json" })

    project = connector("ANR_AAPG").fetch_projects(id: "ANR-23-CE16-0005")[:collection].first

    assert_equal "SOCIALTOUCH", project.acronym
    assert_equal "SOCIALTOUCH", project.name # the AAPG dataset has no project title
    assert_nil project.description
    assert_equal "ANR_AAPG", project.source
  end

  def test_funder_set_by_the_portal_configuration
    stub_request(:get, CORDIS_SEARCH_URL).with(query: hash_including(q: "contenttype='project' AND id='101058785'"))
      .to_return(status: 200, body: fixture("cordis_project.xml"), headers: { "Content-Type" => "application/xml" })
    user = LinkedData::Models::User.new(username: "connector_user", email: "connector_user@example.org", password: "password").save
    funder = LinkedData::Models::Agent.new(agentType: "organization", name: "European Commission", acronym: "EC", creator: user).save
    configs = LinkedData.settings.connectors[:configs]

    configs[:CORDIS][:funder] = funder.id.to_s
    project = connector("CORDIS").fetch_projects(id: "101058785")[:collection].first
    assert_equal funder.id, project.funder.id
    assert_equal "European Commission", project.funder.name

    # an unknown agent is not referenced
    configs[:CORDIS][:funder] = "https://example.org/agents/unknown"
    assert_nil connector("CORDIS").fetch_projects(id: "101058785")[:collection].first.funder
  ensure
    configs[:CORDIS].delete(:funder)
    funder&.delete
    user&.delete
  end

  def test_external_api_errors
    stub_request(:get, CORDIS_SEARCH_URL).with(query: hash_including({})).to_timeout
    error = assert_raises(Connectors::ConnectorError) { connector("CORDIS").fetch_projects(acronym: "EMSO") }
    assert_match(/External API error/, error.message)
  end

  def test_unsupported_source
    assert_raises(Connectors::ConnectorError) { Connectors::Factory.create("UNKNOWN") }
  end

  private

  def connector(source)
    Connectors::Factory.create(source)
  end

  def fixture(name)
    File.read(File.join(DATA_DIR, name))
  end
end
