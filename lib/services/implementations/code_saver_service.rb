module Implementations
  class CodeSaverService
    def initialize(model_id)
      @model_id = model_id
    end

    def save_code(benchmark_id, content)
      create_implementation_dir(benchmark_id)
      file_name = generate_file_name(benchmark_id)

      if implementation_exists?(benchmark_id)
        puts "\nSkipping #{@model_id} for #{benchmark_id} - implementation already exists for this month"
        return false
      end

      File.write(file_name, content)
      puts "\nSaved code to: #{file_name}"
      true
    end

    def save_code_with_prompt_variation(benchmark_id, prompt_name, content)
      create_implementation_dir(benchmark_id)
      file_name = generate_prompt_variation_filename(benchmark_id, prompt_name)

      if implementation_exists_with_prompt_variation?(benchmark_id, prompt_name)
        puts "\nSkipping #{@model_id} with #{prompt_name} prompt for #{benchmark_id} - implementation already exists for this month"
        return false
      end

      File.write(file_name, content)
      puts "\nSaved code to: #{file_name}"
      true
    end

    private

    def create_implementation_dir(benchmark_id)
      dir = implementations_dir(benchmark_id)
      FileUtils.mkdir_p(dir)
    end

    def implementations_dir(benchmark_id)
      Config.implementations_dir(benchmark_id)
    end

    def generate_file_name(benchmark_id)
      timestamp = Time.now.strftime('%m_%Y')
      File.join(implementations_dir(benchmark_id), "#{model_name}_openrouter_#{timestamp}.rb".squeeze('_'))
    end

    def implementation_exists?(benchmark_id)
      file_name = generate_file_name(benchmark_id)
      File.exist?(file_name)
    end

    def generate_prompt_variation_filename(benchmark_id, prompt_name)
      timestamp = Time.now.strftime('%m_%Y')
      File.join(implementations_dir(benchmark_id), "#{model_name}_#{prompt_name}_#{timestamp}.rb".squeeze('_'))
    end

    def implementation_exists_with_prompt_variation?(benchmark_id, prompt_name)
      file_name = generate_prompt_variation_filename(benchmark_id, prompt_name)
      File.exist?(file_name)
    end

    def model_name
      name = if ['deepseek'].any? { |provider| @model_id.include?(provider) }
               RubyLLM.models.find(@model_id).name.split(":").last.strip.tr('-.:() ', '_').downcase
             else
               @model_id.split('/').last.tr('-.:() ', '_').downcase
             end

      @model_id.include?('openai') ? "openai_#{name.gsub('gpt', '')}" : name
    end
  end
end
