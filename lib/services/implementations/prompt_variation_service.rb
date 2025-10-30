require_relative '../../../config'
require_relative 'code_saver_service'

module Implementations
  class PromptVariationService
    def initialize(model_id, benchmark_id)
      @model_id = model_id
      @benchmark_id = benchmark_id
      @code_saver = CodeSaverService.new(model_id)
    end

    def process_all_prompt_variations
      prompt_variations = Config.get_prompt_variations(@benchmark_id)
      
      if prompt_variations.empty?
        puts "No prompt variations found for #{@benchmark_id}. Using default prompt."
        return process_default_prompt
      end

      puts "\nProcessing #{prompt_variations.size} prompt variations for #{@benchmark_id}:"
      puts "Variations: #{prompt_variations.join(', ')}"
      puts "Model: #{@model_id}"
      puts "=" * 60

      prompt_variations.each do |prompt_name|
        process_single_prompt_variation(prompt_name)
      end

      puts "\nCompleted all prompt variations for #{@benchmark_id}"
    end

    private

    def process_single_prompt_variation(prompt_name)
      puts "\nProcessing prompt variation: #{prompt_name}"
      
      prompt_file = Config.benchmark_prompt_variation(@benchmark_id, prompt_name)
      unless File.exist?(prompt_file)
        puts "Warning: Prompt file not found: #{prompt_file}"
        return
      end

      if skip_existing_implementation?(prompt_name)
        puts "Skipping #{@model_id} with #{prompt_name} prompt - implementation already exists"
        return
      end

      begin
        prompt_content = File.read(prompt_file)
        puts "Sending prompt to #{@model_id}..."
        
        response = RubyLLM.chat(model: @model_id).ask(prompt_content)
        content = extract_ruby_code(response.content)
        
        success = @code_saver.save_code_with_prompt_variation(@benchmark_id, prompt_name, content)
        if success
          puts "✅ Successfully generated implementation with #{prompt_name} prompt"
        else
          puts "❌ Failed to save implementation with #{prompt_name} prompt"
        end

      rescue => e
        puts "❌ Error processing #{prompt_name} prompt: #{e.message}"
      end
    end

    def process_default_prompt
      # Fallback to original prompt processing logic
      prompt_file = Config.benchmark_prompt(@benchmark_id)
      return unless File.exist?(prompt_file)

      prompt_content = File.read(prompt_file)
      response = RubyLLM.chat(model: @model_id).ask(prompt_content)
      content = extract_ruby_code(response.content)
      
      @code_saver.save_code(@benchmark_id, content)
    end

    def skip_existing_implementation?(prompt_name)
      @code_saver.send(:implementation_exists_with_prompt_variation?, @benchmark_id, prompt_name)
    end

    def extract_ruby_code(response)
      if response.include?('```ruby')
        response.split('```ruby').last.split('```').first.strip
      else
        response.strip
      end
    end
  end
end