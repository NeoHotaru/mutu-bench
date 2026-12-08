#include <bits/stdc++.h>
using namespace std;

enum validation:int{
  CORRECT = 42,
  WRONG_ANSWER = 43,
  JUDGE_ERROR = 1,
};

int main(int argc, char** argv) {
	ifstream data(argv[1]);
	ifstream jury(argv[2]);
  istream &team=cin;

  if (argc==4){
    freopen((string(argv[3]) + "/feedback.txt").c_str(), "w", stdout);
  } else if (argc!=3){
    cerr<<"usage: "<<argv[0]<<" data.in jury.ans (./feedback) < team.ans"<<endl;
    return 1;
  }

  int n,sx,sy;
  if (not (data>>n>>sx>>sy)){
    cout<<"Unable to read input"<<endl;
    return JUDGE_ERROR;
  }
  vector<string> official_lawn(n);
  for (auto &i: official_lawn){
    if (not (data>>i) or i.size()!=n){
      cout<<"Unable to read all lines of input"<<endl;
      return JUDGE_ERROR;
    }
  }

  string jury_answer;
  if (not (jury>>jury_answer)){
    cout<<"Unable to read jury answer"<<endl;
    return JUDGE_ERROR;
  }
  
  string team_moves_str;
  if (not (team>>team_moves_str)){
    cout<<"Unable to read team answer"<<endl;
    return WRONG_ANSWER;
  }

  // First of all check the case in which team thinks the task is impossible
  if (team_moves_str=="impossible"){
    if (jury_answer=="impossible"){
      return CORRECT;
    }else{
      cout<<"Team says IMPOSSIBLE but jury has an answer"<<endl;
      return WRONG_ANSWER;
    }
  }

  // Now check the team's moves.
  istringstream tss(team_moves_str);
  int team_moves;
  if (not (tss>>team_moves)){
    cout<<"Unable to read team answer as integer"<<endl;
    return WRONG_ANSWER;
  }
  if (team_moves>10*n*n){
    cout<<"Team used too many moves"<<endl;
    return WRONG_ANSWER;
  }

  // Team must generate the same stripes as the input.
  pair<int,int> pos={sx-1,sy-1};
  vector<string> team_lawn(n,string(n, '.'));
  for (int i=0; i<team_moves; i++){
    int dist;
    char dn;
    if (not (team>>dist>>dn)){
      cout<<"Unable to read team instruction "<<i+1<<endl;
      return WRONG_ANSWER;
    }
    if (dist<0 or dist>=n){
      cout<<"Team output an illegal distance: "<<dist<<endl;
      return WRONG_ANSWER;
    }
    while (dist-->0){
      pair<int,int> nos=pos;
      if (dn=='u') nos.first--; else
      if (dn=='d') nos.first++; else
      if (dn=='l') nos.second--; else
      if (dn=='r') nos.second++; else {
        cout<<"Team output an illegal direction: "<<dn<<endl;
        return WRONG_ANSWER;
      }
      if (nos.first<0 or nos.second<0 or nos.first>=n or nos.second>=n){
        cout<<"Team went ouside bounds on instruction "<<i+1<<endl;
        return WRONG_ANSWER;
      }
      team_lawn[pos.first][pos.second]=dn;
      team_lawn[nos.first][nos.second]=dn;
      pos=nos;
    }
  }

  // Check if team answer was valid.
  if (team_lawn!=official_lawn){
    cout<<"Team answer does not generate the right pattern"<<endl;
    for (auto const &i: team_lawn) {
      cout<<"  "<<i<<endl;
    }
    return WRONG_ANSWER;
  }else{
    return CORRECT;
  }
}
