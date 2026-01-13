-module(code_lock).
-behaviour(gen_statem).
-define(NAME, code_lock_3).

-export([start_link/2,stop/0]).
-export([button/1,set_lock_button/1,change_code/1]).
-export([init/1,callback_mode/0,terminate/3]).
-export([handle_event/4]).

start_link(Code, LockButton) ->
    gen_statem:start_link(
        {local,?NAME}, ?MODULE, {Code,LockButton}, []).
stop() ->
    gen_statem:stop(?NAME).

button(Button) ->
    gen_statem:call(?NAME, {button,Button}).
set_lock_button(LockButton) ->
    gen_statem:call(?NAME, {set_lock_button,LockButton}).
change_code(NewCode) ->
    gen_statem:call(?NAME, {change_code, NewCode}).

init({Code,LockButton}) ->
    process_flag(trap_exit, true),
    Data = #{code => Code, length => length(Code), buttons => [], fail_count => 0},
    {ok, {locked,LockButton}, Data}.

callback_mode() ->
    [handle_event_function,state_enter].

%% State: locked
handle_event(enter, _OldState, {locked,_}, Data) ->
    do_lock(),
    {keep_state, Data#{buttons := []}};
handle_event(state_timeout, button, {locked,_}, Data) ->
    {keep_state, Data#{buttons := []}};
handle_event(
  {call, From}, {button, Button}, {locked, LockButton},
  #{code := Code, length := Length, buttons := Buttons, fail_count := FailCount} = Data) ->
    NewButtons =
        if
            length(Buttons) < Length ->
                Buttons;
            true ->
                tl(Buttons)
        end ++ [Button],
    if
        NewButtons =:= Code -> % Correct
            {next_state, {open, LockButton}, Data#{buttons := [], fail_count := 0},
             [{reply, From, ok}]};
        length(NewButtons) =:= Length -> % Incorrect
            NewFailCount = FailCount + 1,
            if
                NewFailCount >= 3 ->
                    {next_state, {suspended, LockButton}, Data#{buttons := [], fail_count := 0},
                     [{reply, From, {error, suspended}}]};
                true ->
                    {keep_state, Data#{buttons := [], fail_count := NewFailCount},
                     [{reply, From, ok}, {state_timeout, 30000, button}]}
            end;
        true -> % Incomplete
            {keep_state, Data#{buttons := NewButtons},
             [{reply, From, ok}, {state_timeout, 30000, button}]}
    end;
%%
%% State: open
handle_event(enter, _OldState, {open,_}, _Data) ->
    do_unlock(),
    {keep_state_and_data,
     [{state_timeout, 10_000, lock}]}; % Time in milliseconds
handle_event(state_timeout, lock, {open,LockButton}, Data) ->
    {next_state, {locked, LockButton}, Data};
handle_event({call, From}, {button, LockButton}, {open, LockButton}, Data) ->
    {next_state, {locked, LockButton}, Data, [{reply, From, ok}]};
handle_event({call, _From}, {button, _}, {open, _}, _Data) ->
    {keep_state_and_data,[postpone]};
handle_event({call, From}, {change_code, NewCode}, {open, _}, Data) ->
    {keep_state, Data#{code := NewCode, length := length(NewCode)},
     [{reply, From, ok}]};
%%
%% State: suspended
handle_event(enter, _OldState, {suspended, _}, _Data) ->
    do_suspend(),
    {keep_state_and_data,
     [{state_timeout, 10_000, wakeup}]};
handle_event(state_timeout, wakeup, {suspended, LockButton}, Data) ->
    {next_state, {locked, LockButton}, Data};
handle_event({call, From}, {button, _}, {suspended, _}, _Data) ->
    {keep_state_and_data, [{reply, From, {error, suspended}}]};
%%
%% Common events
handle_event({call, From}, {change_code, _}, _State, _Data) ->
    {keep_state_and_data, [{reply, From, {error, not_open}}]};
handle_event(
  {call,From}, {set_lock_button,NewLockButton},
  {StateName,OldLockButton}, Data) ->
    {next_state, {StateName,NewLockButton}, Data,
     [{reply,From,OldLockButton}]}.
do_lock() ->
    io:format("Locked~n", []).
do_unlock() ->
    io:format("Open~n", []).
do_suspend() ->
    io:format("Suspended~n", []).

terminate(_Reason, State, _Data) ->
    case State of
        {open, _} -> do_lock();
        _ -> ok
    end,
    ok.
