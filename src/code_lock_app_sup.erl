%%%-------------------------------------------------------------------
%% @doc code_lock_app top level supervisor.
%% @end
%%%-------------------------------------------------------------------

-module(code_lock_app_sup).

-behaviour(supervisor).

-export([start_link/0]).
-export([init/1]).

-define(SERVER, ?MODULE).

start_link() ->
  supervisor:start_link({local, ?SERVER}, ?MODULE, []).

%% sup_flags() = #{strategy => strategy(),         % optional
%%                 intensity => non_neg_integer(), % optional
%%                 period => pos_integer()}        % optional
%% child_spec() = #{id => child_id(),       % mandatory
%%                  start => mfargs(),      % mandatory
%%                  restart => restart(),   % optional
%%                  shutdown => shutdown(), % optional
%%                  type => worker(),       % optional
%%                  modules => modules()}   % optional
init([]) ->
  SupFlags =
    #{strategy => one_for_all,
      intensity => 0,
      period => 1},
  ChildSpecs =
    [#{id => code_lock,
       start => {code_lock, start_link, [[1, 2, 3], 9]},
       restart => permanent,
       type => worker}],
  {ok, {SupFlags, ChildSpecs}}.

%% internal functions
