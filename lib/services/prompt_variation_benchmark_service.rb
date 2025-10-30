require_relative '../format_name_service'
require_relative '../results_service'
require_relative '../results_display_service'
require_relative '../rubocop_evaluation_service'
require_relative '../benchmark_types/benchmark_type_factory'

class PromptVariationBenchmarkService
  extend FormatNameService
  include FormatNameService

  # Type-specific iteration configuration
  ITERATION_CONFIG = {
    performance: 5,        # Multiple iterations for statistical accuracy
    program_fixer: 1       # Single iteration for deterministic tests
  }.freeze

  def initialize(benchmark_id, model_id)
    @benchmark_id = benchmark_id
    @model_id = model_id
    @benchmark_type = BenchmarkTypes::BenchmarkTypeFactory.benchmark_type_for(benchmark_id)
  end

  def run
    prompt_variations = Config.get_prompt_variations(@benchmark_id)
    
    if prompt_variations.empty?
      puts "No prompt variations found for #{@benchmark_id}. Please create prompt variations first."
      return
    end

    puts "\nRunning prompt variation benchmarks for #{format_name(@benchmark_id)}"
    puts "Model: #{@model_id}"
    puts "Prompt variations: #{prompt_variations.join(', ')}"
    puts "=" * 60

    prompt_variations.each do |prompt_variation|
      run_prompt_variation_benchmark(prompt_variation)
    end

    # Display results after all variations are complete
    ResultsDisplayService.display(@benchmark_id)
    
    puts "\nCompleted all prompt variation benchmarks for #{format_name(@benchmark_id)}"
  end

  private

  def run_prompt_variation_benchmark(prompt_variation)
    puts "\n" + "=" * 40
    puts "Running with prompt variation: #{prompt_variation}"
    puts "=" * 40

    implementation_file = find_implementation_file(prompt_variation)
    unless implementation_file
      puts "❌ Implementation not found for prompt variation: #{prompt_variation}"
      puts "Please generate implementations first using PromptVariationService"
      return
    end

    implementation = {
      name: "#{extract_model_name(@model_id)}_#{prompt_variation}",
      file: implementation_file
    }

    run_implementation_iterations(implementation, prompt_variation)
  end

  def find_implementation_file(prompt_variation)
    implementations_dir = Config.implementations_dir(@benchmark_id)
    timestamp = Time.now.strftime('%m_%Y')
    model_name = extract_model_name(@model_id)
    
    # Look for the implementation file with this prompt variation
    pattern = "#{implementations_dir}/#{model_name}_#{prompt_variation}_#{timestamp}.rb"
    return pattern if File.exist?(pattern)
    
    # Also check without timestamp in case file naming is different
    Dir.glob("#{implementations_dir}/#{model_name}_#{prompt_variation}_*.rb").first
  end

  def extract_model_name(model_id)
    # Extract clean model name similar to CodeSaverService logic
    name = if ['deepseek'].any? { |provider| model_id.include?(provider) }
             model_id.split(':').last.strip.tr('-.:() ', '_').downcase
           else
             model_id.split('/').last.tr('-.:() ', '_').downcase
           end

    model_id.include?('openai') ? "openai_#{name.gsub('gpt', '')}" : name
  end

  def run_implementation_iterations(implementation, prompt_variation)
    num_iterations = ITERATION_CONFIG[@benchmark_type] || 1

    puts "\nRunning benchmark with implementation: #{implementation[:name]}"
    puts "Running #{num_iterations} iteration#{'s' if num_iterations > 1} (#{@benchmark_type} type)..."

    results = []
    num_iterations.times do |i|
      print "Iteration #{i + 1}/#{num_iterations}: "
      results << run_in_subprocess(implementation)
    end

    best_result = select_best_result(results)
    rubocop_offenses_count = RubocopEvaluationService.count_offenses(implementation[:file])

    save_and_display_results(implementation, prompt_variation, best_result, rubocop_offenses_count)
  end

  def run_in_subprocess(implementation)
    read, write = IO.pipe
    pid = fork do
      read.close

      # Preserve bundler environment in subprocess
      require 'bundler/setup'
      Bundler.require

      result = run_single_benchmark(implementation)
      write.write(result.to_json)
      write.close
      exit!(0)
    end

    write.close
    result_data = JSON.parse(read.read, symbolize_names: true)
    read.close
    Process.wait(pid)

    execution_time = result_data[:execution_time] || result_data[:primary_metric] || 0
    puts "Execution time: #{execution_time} seconds" if @benchmark_type == :performance
    result_data
  end

  def run_single_benchmark(implementation)
    benchmark_file = Config.benchmark_file(@benchmark_id)
    
    unless File.exist?("#{benchmark_file}.rb")
      puts "Benchmark file not found: #{benchmark_file}.rb"
      return { execution_time: 0, error: 'Benchmark file not found' }
    end

    load "#{benchmark_file}.rb"
    
    benchmark_config = Config.benchmark_config(@benchmark_id)
    benchmark_class = Object.const_get(benchmark_config[:class_name])
    
    load implementation[:file]
    
    benchmark_instance = benchmark_class.new
    benchmark_instance.run
  rescue => e
    puts "Error running benchmark: #{e.message}"
    { execution_time: 0, error: e.message }
  end

  def select_best_result(results)
    return results.first if results.size == 1

    if @benchmark_type == :performance
      select_best_performance_result(results)
    else
      # For program_fixer, just take the first result since there's only one iteration
      results.first
    end
  end

  def select_best_performance_result(results)
    # Select result with best (minimum) execution time
    results.min_by { |result| result[:execution_time] || Float::INFINITY }
  end

  def save_and_display_results(implementation, prompt_variation, result, rubocop_offenses_count)
    results_service = ResultsService.new(Config.results_file(@benchmark_id), @benchmark_id)
    results_service.add_result_with_prompt_variation(
      implementation[:name],
      prompt_variation,
      result,
      rubocop_offenses_count
    )

    puts "✅ Completed benchmark for #{implementation[:name]} with #{prompt_variation} prompt"
  end
end