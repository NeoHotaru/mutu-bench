#include "validation.h"

int main(int argc, char *argv[]) {
    std::ifstream in(argv[1]);
    std::ifstream ans(argv[2]);
    OutputValidator v(argc, argv);

    int n;
    in >> n;

    int k;
    ans >> k;
    std::vector<long long> a(k);
    for (auto& x: a)
        ans >> x;

    int team_k = v.read_integer("k", 0, n);
    v.newline();
    v.check(team_k == k, "Jury and contestant output sizes differ");
    auto team_a = v.read_integers("a", k, 1, n, UniqueTag{});
    std::ranges::sort(a);
    std::ranges::sort(team_a);
    v.check(team_a == a, "Jury and contestant vertex sets differ");
}
