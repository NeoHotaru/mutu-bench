#include "validation.h"

#include <algorithm>
#include <array>
#include <filesystem>
#include <fstream>
#include <string>

// State file, if present, will contain:
// Teams output on the first pass.
// The second pass output should match this exactly.
struct State {
    std::vector<std::string> grid;
};

State read_state(const std::filesystem::path& state_file) {
    State state;
    std::ifstream state_stream(state_file);

    std::string line;
    while (std::getline(state_stream, line)) {
        state.grid.push_back(line);
    }

    return state;
}

void write_state(const std::filesystem::path& state_file, const State& state) {
    std::ofstream state_stream(state_file);

    for (const auto& row : state.grid) {
        state_stream << row << std::endl;
    }
}

int main(int argc, char* argv[]) {
    std::ifstream in(argv[1]);
    OutputValidator v(argc, argv);
    v.set_WA_handler([&]() {
        std::ofstream judgemessage{std::filesystem::path(argv[3]) / "judgemessage.txt"};
        judgemessage << "WA" << std::endl;
    });

    std::filesystem::path state_file    = std::filesystem::path(argv[3]) / "state.txt";
    std::filesystem::path nextpath_file = std::filesystem::path(argv[3]) / "nextpass.in";

    std::string pass;
    in >> pass;
    int width, height;
    in >> height >> width;

    if(pass == "captain") {
        // first pass; teams output should have replaced a single . by an X
        bool single_change = false;
        State state;
        std::vector<std::string> contestant_rows;
        for(int r = 0; r < height; ++r) {
            std::string in_row, contestant_row;
            in >> in_row;
            contestant_row = v.read_string("contestant_row", width, width, "[~.#xX]");
            for (int c = 0; c < width; ++c) {
                contestant_row[c] = std::toupper(contestant_row[c]);
            }
            state.grid.push_back(contestant_row);
            for (int c = 0; c < width; ++c) {
                if (in_row[c] != contestant_row[c]) {
                    v.check(!single_change, "Team changed multiple characters in the input.");
                    v.check(in_row[c] == '.' && contestant_row[c] == 'X', "Team changed '" + std::to_string(in_row[c]) + "' with '" + std::to_string(contestant_row[c]) + "'.");
                    single_change = true;
                }
                if (contestant_row[c] == '#') { // override to hide the treasure
                    contestant_row[c] = 'X';
                }
            }
            contestant_rows.push_back(contestant_row);
        }
        v.eof();
        // Only if everything succeeded, write nextpass
        std::ofstream nextpass{nextpath_file};
        nextpass << "matey" << std::endl;
        nextpass << height << " " << width << std::endl;
        for (const auto& row : contestant_rows) {
            nextpass << row << std::endl;
        }
        write_state(state_file, state);
    } else {
        // second pass; teams output should match the stored state
        State state = read_state(state_file);
        std::remove(nextpath_file.c_str());
        for(int r = 0; r < height; ++r) {
            std::string contestant_row = v.read_string("contestant_row", width, width, "[~.#xX]");
            for (int c = 0; c < width; ++c) {
                contestant_row[c] = std::toupper(contestant_row[c]);
            }
            v.check(contestant_row == state.grid[r], "Teams output mismatched actual treasure map on row " + std::to_string(r));
        }
    }
    return 0;
}
