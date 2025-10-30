require_relative 'config/ruby_llm'

module Config
  module_function

  def root_path
    Dir.pwd
  end

  def benchmarks
    benchmark_configs.keys
  end

  def benchmark_configs
    {
      'lru_cache' => { type: :performance, class_name: 'LruCacheBenchmark' },
      'graph_shortest_paths' => { type: :performance, class_name: 'GraphShortestPathsBenchmark' },
      'run_length_encoding' => { type: :performance, class_name: 'RunLengthEncodingBenchmark' },
      'csv_processor' => { type: :performance, class_name: 'CsvProcessorBenchmark' },
      'vending_machine' => { type: :program_fixer, class_name: 'VendingMachineBenchmark' },
      'calendar' => { type: :program_fixer, class_name: 'CalendarBenchmark' },
      'parking_garage' => { type: :program_fixer, class_name: 'ParkingGarageBenchmark' },
      'school_library' => { type: :program_fixer, class_name: 'SchoolLibraryBenchmark' }
    }
  end

  def benchmark_config(benchmark_id)
    benchmark_configs[benchmark_id] || { type: :performance,
                                         class_name: "#{format_benchmark_name(benchmark_id)}Benchmark" }
  end

  def benchmarks_by_type(type)
    benchmark_configs.select { |_, config| config[:type] == type }.keys
  end

  def results_dir
    'results'
  end

  def implementations_dir(benchmark_id)
    benchmark_type = benchmark_configs[benchmark_id]&.dig(:type) || :performance
    "implementations/#{benchmark_type}/#{benchmark_id}"
  end

  def results_file(benchmark_id)
    benchmark_type = benchmark_configs[benchmark_id]&.dig(:type) || :performance
    "#{results_dir}/#{benchmark_type}/#{benchmark_id}.json"
  end

  def benchmark_file(benchmark_id)
    benchmark_type = benchmark_configs[benchmark_id]&.dig(:type) || :performance
    "benchmarks/#{benchmark_type}/#{benchmark_id}/benchmark"
  end

  def benchmark_prompt(benchmark_id)
    benchmark_type = benchmark_configs[benchmark_id]&.dig(:type) || :performance
    "benchmarks/#{benchmark_type}/#{benchmark_id}/prompt"
  end

  def benchmark_prompts_dir(benchmark_id)
    benchmark_type = benchmark_configs[benchmark_id]&.dig(:type) || :performance
    "benchmarks/#{benchmark_type}/#{benchmark_id}/prompts"
  end

  def benchmark_prompt_variation(benchmark_id, prompt_name)
    "#{benchmark_prompts_dir(benchmark_id)}/#{prompt_name}.prompt"
  end

  def get_prompt_variations(benchmark_id)
    prompts_dir = benchmark_prompts_dir(benchmark_id)
    return [] unless Dir.exist?(prompts_dir)
    
    Dir.glob("#{prompts_dir}/*.prompt").map { |f| File.basename(f, '.prompt') }.sort
  end

  def has_prompt_variations?(benchmark_id)
    !get_prompt_variations(benchmark_id).empty?
  end

  private

  def format_benchmark_name(benchmark_id)
    benchmark_id.split('_').map(&:capitalize).join
  end
end
