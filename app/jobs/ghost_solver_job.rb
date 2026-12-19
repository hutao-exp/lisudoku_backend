class GhostSolverJob < ApplicationJob
  queue_as :ghost

  MIN_RUN_SECONDS = 30

  def perform
    start_time = Time.now
    while Time.now - start_time < MIN_RUN_SECONDS
      replay_solution
      sleep 2
    end
  end

  private

  def replay_solution
    all_solutions = UserSolution.cached_tv_all
    user_solution = all_solutions.sample

    return 1000 if user_solution.blank?

    logger.info "Playing user solution #{user_solution.id} to TV"

    tv_id = "ghost_#{user_solution.puzzle_id}_#{SecureRandom.urlsafe_base64(2)}"
    solved = false
    selected_cells = []
    puzzle = user_solution.puzzle
    grid_size = puzzle.constraints['grid_size']
    grid = Array.new(grid_size) { Array.new(grid_size) }
    cell_marks = Array.new(grid_size) { Array.new(grid_size) { {} } }
    tv_puzzle = {
      tv_id: tv_id,
      grid: grid,
      cell_marks: cell_marks,
      selected_cells: selected_cells,
      solved: solved,
      updated_at: Time.now.iso8601,
      created_at: Time.now.iso8601,
      **puzzle.slice(:constraints, :variant, :difficulty),
    }
    broadcast_update(tv_puzzle)

    prev_time = 0
    prev_broadcast_time = nil
    user_solution.steps.each do |step|
      type, cells, value, crt_time = step.values_at('type', 'cells', 'value', 'time')

      max_time = %w[corner_mark center_mark].include?(type) ? 2 : 7
      delay_time = [crt_time - prev_time, max_time].min
      prev_time = crt_time

      sleep delay_time if delay_time > 0

      # smooth transition from previous data
      if cells.blank?
        cells = [ step['cell'] ]
      end

      cells.each do |cell|
        row, col = cell.values_at('row', 'col')
        if type == 'corner_mark'
          cell_marks[row][col]['cornerMarks'] ||= []
          if cell_marks[row][col]['cornerMarks'].include?(value)
            cell_marks[row][col]['cornerMarks'].delete(value)
          else
            cell_marks[row][col]['cornerMarks'] << value
          end
        elsif type == 'center_mark'
          cell_marks[row][col]['centerMarks'] ||= []
          if cell_marks[row][col]['centerMarks'].include?(value)
            cell_marks[row][col]['centerMarks'].delete(value)
          else
            cell_marks[row][col]['centerMarks'] << value
          end
        elsif type == 'delete'
          grid[row][col] = nil
          cell_marks[row][col] = {}
        elsif type == 'digit'
          grid[row][col] = value
        end
      end

      tv_puzzle[:selected_cells] = cells

      if prev_broadcast_time.nil? || crt_time - prev_broadcast_time >= 1
        broadcast_update(tv_puzzle)
        prev_broadcast_time = crt_time
      end
    end

    tv_puzzle[:solved] = true
    broadcast_update(tv_puzzle)

    sleep 10

    broadcast_remove(tv_id)
  end

  def broadcast_update(tv_puzzle)
    tv_puzzle[:updated_at] = Time.now.iso8601
    ActionCable.server.broadcast(TvChannel::CHANNEL_NAME, {
      type: TvChannel::MESSAGE_TYPES[:puzzle_update],
      data: tv_puzzle,
    })
  end

  def broadcast_remove(tv_id)
    puzzle_remove_message = {
      type: TvChannel::MESSAGE_TYPES[:puzzle_remove],
      data: [ tv_id ],
    }
    ActionCable.server.broadcast(TvChannel::CHANNEL_NAME, puzzle_remove_message)
  end
end
