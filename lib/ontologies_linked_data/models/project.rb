module LinkedData
  module Models
    class Project < LinkedData::Models::Base
      model :project, :name_with => :acronym,
            rdf_type: lambda { |*x| RDF::URI.new('https://schema.org/ResearchProject') }

      # Required attributes
      attribute :acronym, enforce: [:unique, :existence, lambda { |inst,attr| validate_acronym(inst,attr) }], 
                namespace: :frapo, property: :hasAcronym
                
      attribute :creator, enforce: [:existence, :user, :list], 
                namespace: :foaf, property: :Agent
                
      attribute :created, enforce: [:date_time], :default => lambda {|x| DateTime.now },
                namespace: :dcterms, property: :created
                
      attribute :updated, enforce: [:date_time], :default => lambda {|x| DateTime.now },
                namespace: :dcterms, property: :modified
                
      # not named type: the API clients read @type, the JSON-LD type of the resources, as type
      attribute :projectType, enforce: [:existence, lambda { |inst, attr| validate_enforced_values(inst, attr) }],
                enforcedValues: %w[FundedProject NonFundedProject],
                namespace: :foaf, property: :Project
                
      attribute :name, enforce: [:existence],
                namespace: :foaf, property: :name
                
      attribute :homePage, enforce: [:uri, :existence, lambda { |inst, attr| validate_http_url(inst, attr) }],
                namespace: :foaf, property: :homepage
                
      attribute :description, enforce: [:existence],
                namespace: :dc, property: :description
                
      attribute :ontologyUsed, enforce: [:ontology, :list, :existence],
                namespace: :metadata, property: :ontologyUsed
                
      attribute :source, enforce: [lambda { |inst, attr| validate_enforced_values(inst, attr) }],
                enforcedValues: lambda { self.project_sources },
                namespace: :schema, property: :isBasedOn

      attribute :keywords, enforce: [:list, :existence],
                namespace: :frapo, property: :hasKeyword
      
      # Optional attributes
      attribute :contact, enforce: [:Agent, :list],
                namespace: :schema, property: :contactPoint
                
      attribute :organization, enforce: [:Agent],
                namespace: :frapo, property: :isSupportedBy
                
      attribute :logo, enforce: [:uri, lambda { |inst, attr| validate_http_url(inst, attr) }],
                namespace: :foaf, property: :logo
      
      attribute :grant_number, enforce: [:string],
                namespace: :dcterms, property: :identifier
                
      attribute :start_date, enforce: [:date_time],
                namespace: :frapo, property: :hasStartDate
                
      attribute :end_date, enforce: [:date_time, lambda { |inst, attr| validate_dates(inst, attr) }],
          namespace: :frapo, property: :hasEndDate

                
      attribute :funder, enforce: [:Agent],
                namespace: :frapo, property: :isFundedBy

      embed :contact, :organization, :funder
      serialize_default :acronym, :projectType, :name, :homePage, :description, 
                      :ontologyUsed, :created, :updated, :keywords,
                      :contact, :organization, :grant_number, :start_date, 
                      :end_date, :funder, :logo, :source, :creator

      write_access :creator
      access_control_load :creator

      links_load :acronym
      link_to LinkedData::Hypermedia::Link.new("ui", lambda { |p| "https://#{LinkedData.settings.ui_host}/projects/#{p.acronym}" }, self.uri_type)

      def self.validate_acronym(inst, attr)
        inst.bring(attr) if inst.bring?(attr)
        acronym = inst.send(attr)

        return [] if acronym.nil?

        errors = []

        if acronym.match(/\A[^a-z^A-Z]{1}/)
          errors << [:start_with_letter, "`acronym` must start with a letter"]
        end

        if acronym.match(/[a-z]/)
          errors << [:capital_letters, "`acronym` must be all capital letters"]
        end

        if acronym.match(/[^-_0-9a-zA-Z]/)
          errors << [:special_characters, "`acronym` must only contain the following characters: -, _, letters, and numbers"]
        end

        if acronym.match(/.{17,}/)
          errors << [:length, "`acronym` must be sixteen characters or less"]
        end

        return errors.flatten
      end


      def self.validate_dates(inst, attr)
        inst.bring(:start_date) if inst.bring?(:start_date)
        inst.bring(attr) if inst.bring?(attr)
        
        start_date = inst.start_date
        end_date = inst.send(attr)
        
        return [] if start_date.nil? || end_date.nil?
        
        if start_date >= end_date
          return [:invalid_date_range, "Start date must be before end date"]
        end
        
        return []
      end

      # RDF::URI#valid? also accepts schemes like javascript:, only web links are displayed as links in the UI
      def self.validate_http_url(inst, attr)
        inst.bring(attr) if inst.bring?(attr)
        url = inst.send(attr)

        return [] if url.nil? || url.to_s.match?(%r{\Ahttps?://}i)

        [:http_url, "`#{attr}` must be an http or https URL"]
      end

      # Goo doesn't check enforcedValues, case insensitive as some existing sources are stored in lowercase
      def self.validate_enforced_values(inst, attr)
        inst.bring(attr) if inst.bring?(attr)
        value = inst.send(attr)
        return [] if value.nil?

        allowed = attribute_settings(attr)[:enforcedValues]
        allowed = allowed.call if allowed.respond_to?(:call)
        return [] if Array(allowed).any? { |v| v.to_s.casecmp?(value.to_s) }

        [:enforced_values, "`#{attr}` must be one of: #{Array(allowed).join(', ')}"]
      end

      def self.project_sources
        LinkedData.settings.connectors[:available_sources].keys
      end
    end
  end
end