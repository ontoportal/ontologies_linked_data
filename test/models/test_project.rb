require_relative "../test_case"

class TestProject < LinkedData::TestCase

  def self.before_suite
    self.new("before_suite").teardown
  end

  def self.after_suite
    self.new("after_suite").teardown
  end

  def setup
    super
    @user = LinkedData::Models::User.new({:username => "test_user", :email => "test_user@example.org", :password => "password"})
    @user.save
    @ont = LinkedData::Models::Ontology.new({:acronym => "TST_ONT", :name => "Test Ontology", :administeredBy => [@user]})
    @ont.save
    # Create valid project parameters
    @project_params = {
      :name => "Great Project",
      :acronym => "GP",
      :creator => [@user],
      :created => DateTime.now,
      :homePage => RDF::IRI.new("http://valid.uri.com"),
      :description => "This is a test project",
      :projectType => "NonFundedProject",
      :keywords => ["testing"],
      :ontologyUsed => [@ont],
    }
  end

  def teardown
    super
    # projects first, an ontology can't be deleted while a project only uses this one
    delete_goo_models(LinkedData::Models::Project.where.all)
    delete_goo_models(LinkedData::Models::Ontology.where.all)
    delete_goo_models(LinkedData::Models::User.where.all)
    @user = nil
    @ont = nil
    @project_params = nil
  end

  def test_project_acronym
    p = LinkedData::Models::Project.new
    assert (not p.valid?)
    p.acronym = @project_params[:acronym]
    assert (not p.valid?) # Other attributes generate errors
    assert_equal(true, p.errors[:acronym].nil?)
  end

  def test_project_created
    # Ensure there is no 'created' parameter so the model creates a default value
    @project_params.delete :created
    model_created_test(LinkedData::Models::Project.new(@project_params)) # method from test_case.rb
  end

  def test_project_creator
    model_creator_test(LinkedData::Models::Project.new(acronym: "TST_PRJ"), @user)
  end

  def test_project_creator_multiple
    p = LinkedData::Models::Project.new

    # Missing attributes.
    assert_equal(false, p.valid?, p.errors)

    # Required attributes present.
    p.name = @project_params[:name]
    p.acronym = @project_params[:acronym]
    p.description = @project_params[:description]
    p.creator = @project_params[:creator]
    p.homePage = @project_params[:homePage]
    p.projectType = @project_params[:projectType]
    p.source = @project_params[:source]
    p.keywords = @project_params[:keywords]
    p.ontologyUsed = @project_params[:ontologyUsed]
    assert p.valid?, p.errors

    # Creator attribute not a list.
    p.creator = @user
    assert_equal(false, p.valid?, p.errors)

    # Creator attribute is a list.
    users = Array.new(3) { LinkedData::Models::User.new }
    users.each_with_index do |user, i|
      user.username = "Test User #{i}"
      user.email = "test_user#{i}@example.org"
      user.password = 'password'
      user.save
      assert user.valid?, user.errors
    end
    p.creator = users
    assert p.valid?, p.errors

    # Proper number of creators.
    p.save
    p1 = LinkedData::Models::Project.where(creator: [username: 'Test User 0']).first
    p1.bring(creator: [:username])
    assert_equal(3, p1.creator.length)

    # Proper list of users in creator attribute.
    creators = p1.creator.sort { |a,b| a.username <=> b.username }
    creators.zip(users).map { |x,y| assert x.id == y.id }
  end

  def test_project_description
    p = LinkedData::Models::Project.new
    assert (not p.valid?)
    p.description = @project_params[:description]
    assert (not p.valid?) # Other attributes generate errors
    assert_equal(true, p.errors[:description].nil?)
  end

  def test_project_homePage
    p = LinkedData::Models::Project.new
    assert (not p.valid?)
    # This should be a valid URI, this is not:
    p.homePage = "test homePage"
    assert (not p.valid?) # Other attributes generate errors
    assert_equal(false, p.errors[:homePage].nil?)
    # homePage should be a valid URI, this should be:
    p.homePage = @project_params[:homePage]
    assert (not p.valid?) # Other attributes generate errors
    assert_equal(true, p.errors[:homePage].nil?)
    # Only web URLs, other schemes like javascript: are valid URIs
    p.homePage = RDF::URI.new("javascript:alert(document.domain)")
    assert (not p.valid?)
    assert_equal(false, p.errors[:homePage].nil?)
    p.homePage = RDF::URI.new("https://valid.uri.com")
    assert (not p.valid?) # Other attributes generate errors
    assert_equal(true, p.errors[:homePage].nil?)
  end

  def test_project_logo
    p = LinkedData::Models::Project.new(@project_params)
    p.logo = RDF::URI.new("javascript:alert(document.domain)")
    assert (not p.valid?)
    assert_equal(false, p.errors[:logo].nil?)
    p.logo = RDF::URI.new("https://example.org/logo.png")
    assert p.valid?, p.errors
  end

  def test_project_dates
    p = LinkedData::Models::Project.new(@project_params)
    p.start_date = DateTime.now
    p.end_date = DateTime.now - 30
    assert (not p.valid?)
    assert_equal(false, p.errors[:end_date].nil?)
    p.end_date = DateTime.now + 30
    assert p.valid?, p.errors
  end

  def test_project_name
    p = LinkedData::Models::Project.new
    assert (not p.valid?)
    ## In goo, the name is prefixed with a URI namespace.
    ## name should be a valid URI, this is not:
    #p.name = "test name"
    #assert (not p.valid?) # Other attributes generate errors
    #assert_equal(false, p.errors[:name].nil?)
    # name should be a valid URI, this should be:
    p.name = "test_name"
    assert (not p.valid?) # Other attributes generate errors
    assert_equal(true, p.errors[:name].nil?)
  end

  def test_project_ontologyUsed
    p = LinkedData::Models::Project.new
    assert (not p.valid?)
    p.ontologyUsed = "this string will fail"
    assert (not p.valid?)
    assert_equal(false, p.errors[:ontologyUsed].nil?)
    p.ontologyUsed = @project_params[:ontologyUsed]
    assert (not p.valid?) # Other attributes generate errors
    assert_equal(true, p.errors[:ontologyUsed].nil?)
  end

  def test_project_projectType
    p = LinkedData::Models::Project.new
    assert (not p.valid?)
    # Invalid type
    p.projectType = "InvalidType"
    assert (not p.valid?)
    assert_equal(false, p.errors[:projectType].nil?)
    # Valid type
    p.projectType = "FundedProject"
    assert (not p.valid?) # Other attributes generate errors
    assert_equal(true, p.errors[:projectType].nil?)
  end

  def test_project_source
    p = LinkedData::Models::Project.new
    assert (not p.valid?)
    # Invalid source
    p.source = "INVALID_SOURCE"
    assert (not p.valid?)
    assert_equal(false, p.errors[:source].nil?)
    # Valid source
    p.source = LinkedData::Models::Project.project_sources.first
    assert (not p.valid?) # Other attributes generate errors
    assert_equal(true, p.errors[:source].nil?)
    # Some existing projects have their source in lowercase
    p.source = LinkedData::Models::Project.project_sources.first.downcase
    assert (not p.valid?) # Other attributes generate errors
    assert_equal(true, p.errors[:source].nil?)
  end

  def test_valid_project
    # The setup project parameters should be valid
    p = LinkedData::Models::Project.new(@project_params)
    assert_equal(true, p.valid?, "Invalid project parameters: #{p.errors}")
    
    # Incrementally evaluate project validity
    p = LinkedData::Models::Project.new
    assert (not p.valid?)
    
    # Add required attributes
    p.name = @project_params[:name]
    p.acronym = @project_params[:acronym]
    p.homePage = @project_params[:homePage]
    p.description = @project_params[:description]
    p.projectType = @project_params[:projectType]
    p.source = @project_params[:source]
    assert (not p.valid?)
    
    # Invalid creator and ontologyUsed types
    p.creator = "test_user" # must be LinkedData::Model::User
    assert (not p.valid?)
    p.ontologyUsed = "TEST_ONT" # must be array of LinkedData::Model::Ontology
    assert (not p.valid?)
    
    # Complete valid project
    p.creator = @project_params[:creator]
    p.ontologyUsed = @project_params[:ontologyUsed]
    p.keywords = @project_params[:keywords]
    assert p.valid?, p.errors
  end

  def test_optional_attributes
    p = LinkedData::Models::Project.new(@project_params)
    assert p.valid?, p.errors
    
    # Test optional attributes
    p.keywords = ["keyword1", "keyword2"]
    assert p.valid?, p.errors
    
    # Test date attributes
    p.start_date = DateTime.now - 30
    p.end_date = DateTime.now + 30
    assert p.valid?, p.errors
    
    # Test grant number
    p.grant_number = "GRANT-123"
    assert p.valid?, p.errors
    
    # Test adding logo
    p.logo = RDF::IRI.new("http://example.org/logo.png")
    assert p.valid?, p.errors
  end

  def test_agent_attributes
    p = LinkedData::Models::Project.new(@project_params)
    assert p.valid?, p.errors

    contact = LinkedData::Models::Agent.new(agentType: "person", name: "John Doe", email: "john@example.org", creator: @user).save
    org = LinkedData::Models::Agent.new(agentType: "organization", name: "Example University", homepage: "http://university.example.org", creator: @user).save
    funder = LinkedData::Models::Agent.new(agentType: "organization", name: "Funding Agency", homepage: "http://funder.example.org", creator: @user).save

    p.contact = [contact]
    p.organization = org
    p.funder = funder
    assert p.valid?, p.errors

    # agents must exist and contacts is a list
    p.contact = contact
    assert (not p.valid?)
    assert_equal(false, p.errors[:contact].nil?)
  ensure
    [contact, org, funder].compact.each { |agent| agent.delete if agent.persistent? }
  end

  def test_project_lifecycle
    model_lifecycle_test(LinkedData::Models::Project.new(@project_params))
  end

  def test_project_ui_link
    p = LinkedData::Models::Project.new(@project_params)
    assert_equal "https://#{LinkedData.settings.ui_host}/projects/#{p.acronym}", LinkedData::Hypermedia.generate_links(p)['ui']
  end

  def test_ontology_deletion_removes_it_from_projects
    other_ont = LinkedData::Models::Ontology.new(acronym: "TST_ONT_2", name: "Test Ontology 2", administeredBy: [@user]).save
    LinkedData::Models::Project.new(@project_params.merge(ontologyUsed: [@ont, other_ont])).save

    other_ont.delete

    p = LinkedData::Models::Project.find(@project_params[:acronym]).include(:ontologyUsed).first
    assert_equal [@ont.id], p.ontologyUsed.map(&:id)
  end

  def test_ontology_deletion_blocked_when_a_project_needs_it
    LinkedData::Models::Project.new(@project_params).save

    assert_raises(LinkedData::Models::Ontology::ProjectsDependencyError) { @ont.delete }

    assert LinkedData::Models::Ontology.find(@ont.acronym).first, "the ontology must not be deleted"
    p = LinkedData::Models::Project.find(@project_params[:acronym]).include(:ontologyUsed).first
    assert_equal [@ont.id], p.ontologyUsed.map(&:id)
  end

  def test_ontology_deletion_updates_projects_of_other_users
    project_owner = LinkedData::Models::User.new(username: "project_owner", email: "owner@example.org", password: "password").save
    other_ont = LinkedData::Models::Ontology.new(acronym: "TST_ONT_2", name: "Test Ontology 2", administeredBy: [@user]).save
    LinkedData::Models::Project.new(@project_params.merge(creator: [project_owner], ontologyUsed: [@ont, other_ont])).save

    old_security_setting = LinkedData.settings.enable_security
    LinkedData.settings.enable_security = true
    Thread.current[:remote_user] = @user
    begin
      other_ont.delete
    ensure
      LinkedData.settings.enable_security = old_security_setting
      Thread.current[:remote_user] = nil
    end

    p = LinkedData::Models::Project.find(@project_params[:acronym]).include(:ontologyUsed).first
    assert_equal [@ont.id], p.ontologyUsed.map(&:id)
  end
end