-- ============================================================================
-- SUPABASE MIGRATION: Listen Together Rooms (Synchronized Group Playback)
-- Applied to project pxyyzwxvqrbedvlbtltq as version 20261230075702
-- Hardened: explicit search_path, TO authenticated policies, least-privilege grants,
-- auth.uid() guards, idempotent policy creation, empty-array guard in reorder_room_queue.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. TABLES
CREATE TABLE IF NOT EXISTS public.rooms (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code TEXT UNIQUE NOT NULL,
    admin_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ended_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS public.room_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    room_id UUID NOT NULL REFERENCES public.rooms(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    role TEXT NOT NULL CHECK (role IN ('admin', 'controller', 'listener')),
    display_name TEXT NOT NULL DEFAULT 'Music Lover',
    avatar_url TEXT DEFAULT '',
    is_ready BOOLEAN NOT NULL DEFAULT false,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    left_at TIMESTAMPTZ,
    CONSTRAINT uq_room_member UNIQUE (room_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.room_playback_state (
    room_id UUID PRIMARY KEY REFERENCES public.rooms(id) ON DELETE CASCADE,
    current_track_id TEXT,
    current_track_metadata JSONB,
    is_playing BOOLEAN NOT NULL DEFAULT false,
    position_ms INTEGER NOT NULL DEFAULT 0,
    scheduled_start_server_ms BIGINT DEFAULT 0,
    updated_at_server TIMESTAMPTZ NOT NULL DEFAULT now(),
    version INTEGER NOT NULL DEFAULT 1,
    updated_by UUID REFERENCES auth.users(id)
);

CREATE TABLE IF NOT EXISTS public.room_queue (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    room_id UUID NOT NULL REFERENCES public.rooms(id) ON DELETE CASCADE,
    track_id TEXT NOT NULL,
    track_metadata JSONB NOT NULL,
    position INTEGER NOT NULL DEFAULT 0,
    added_by UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    added_by_name TEXT NOT NULL DEFAULT 'Listener',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2. INDEXES
CREATE INDEX IF NOT EXISTS idx_rooms_code ON public.rooms(code) WHERE is_active = true;
CREATE INDEX IF NOT EXISTS idx_room_members_room ON public.room_members(room_id) WHERE left_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_room_members_user ON public.room_members(user_id) WHERE left_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_room_queue_room ON public.room_queue(room_id, position ASC);

-- 3. REALTIME PUBLICATION
DO $$
BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rooms;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$
BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.room_members;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$
BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.room_playback_state;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$
BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.room_queue;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- 4. RLS ENABLE
ALTER TABLE public.rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.room_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.room_playback_state ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.room_queue ENABLE ROW LEVEL SECURITY;

-- 5. HELPER FUNCTIONS
CREATE OR REPLACE FUNCTION public.is_room_active_member(p_room_id UUID, p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.room_members
        WHERE room_id = p_room_id
          AND user_id = p_user_id
          AND left_at IS NULL
    );
$$;

CREATE OR REPLACE FUNCTION public.get_room_member_role(p_room_id UUID, p_user_id UUID)
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT role FROM public.room_members
    WHERE room_id = p_room_id
      AND user_id = p_user_id
      AND left_at IS NULL
    LIMIT 1;
$$;

-- 6. RLS POLICIES (TO authenticated, idempotent)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'rooms' AND policyname = 'Active members can view room') THEN
        CREATE POLICY "Active members can view room"
            ON public.rooms FOR SELECT TO authenticated
            USING (public.is_room_active_member(id, auth.uid()) OR admin_id = auth.uid());
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'rooms' AND policyname = 'Admin can update room') THEN
        CREATE POLICY "Admin can update room"
            ON public.rooms FOR UPDATE TO authenticated
            USING (admin_id = auth.uid());
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'room_members' AND policyname = 'Members can view room members') THEN
        CREATE POLICY "Members can view room members"
            ON public.room_members FOR SELECT TO authenticated
            USING (public.is_room_active_member(room_id, auth.uid()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'room_members' AND policyname = 'Users can update their own non-role fields or admin can manage') THEN
        CREATE POLICY "Users can update their own non-role fields or admin can manage"
            ON public.room_members FOR UPDATE TO authenticated
            USING (
                user_id = auth.uid() OR
                EXISTS (SELECT 1 FROM public.rooms WHERE id = room_members.room_id AND admin_id = auth.uid())
            )
            WITH CHECK (
                EXISTS (SELECT 1 FROM public.rooms WHERE id = room_members.room_id AND admin_id = auth.uid())
                OR (
                    user_id = auth.uid()
                    AND role = public.get_room_member_role(room_id, auth.uid())
                )
            );
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'room_playback_state' AND policyname = 'Members can view playback state') THEN
        CREATE POLICY "Members can view playback state"
            ON public.room_playback_state FOR SELECT TO authenticated
            USING (public.is_room_active_member(room_id, auth.uid()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'room_playback_state' AND policyname = 'Admin and controllers can update playback state') THEN
        CREATE POLICY "Admin and controllers can update playback state"
            ON public.room_playback_state FOR UPDATE TO authenticated
            USING (public.get_room_member_role(room_id, auth.uid()) IN ('admin', 'controller'));
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'room_queue' AND policyname = 'Members can view queue') THEN
        CREATE POLICY "Members can view queue"
            ON public.room_queue FOR SELECT TO authenticated
            USING (public.is_room_active_member(room_id, auth.uid()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'room_queue' AND policyname = 'Admin and controllers can insert queue items') THEN
        CREATE POLICY "Admin and controllers can insert queue items"
            ON public.room_queue FOR INSERT TO authenticated
            WITH CHECK (public.get_room_member_role(room_id, auth.uid()) IN ('admin', 'controller'));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'room_queue' AND policyname = 'Admin and controllers can update queue items') THEN
        CREATE POLICY "Admin and controllers can update queue items"
            ON public.room_queue FOR UPDATE TO authenticated
            USING (public.get_room_member_role(room_id, auth.uid()) IN ('admin', 'controller'));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'room_queue' AND policyname = 'Admin and controllers can delete queue items') THEN
        CREATE POLICY "Admin and controllers can delete queue items"
            ON public.room_queue FOR DELETE TO authenticated
            USING (public.get_room_member_role(room_id, auth.uid()) IN ('admin', 'controller'));
    END IF;
END $$;

-- 7. DEFENSE-IN-DEPTH TRIGGER
CREATE OR REPLACE FUNCTION public.prevent_member_role_self_escalation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF NEW.role IS DISTINCT FROM OLD.role THEN
        IF NOT EXISTS (
            SELECT 1 FROM public.rooms
            WHERE id = OLD.room_id AND admin_id = auth.uid()
        ) THEN
            RAISE EXCEPTION 'Only room admins may change member roles';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_prevent_member_role_self_escalation ON public.room_members;
CREATE TRIGGER trg_prevent_member_role_self_escalation
    BEFORE UPDATE ON public.room_members
    FOR EACH ROW
    EXECUTE FUNCTION public.prevent_member_role_self_escalation();

-- 8. RPC FUNCTIONS
CREATE OR REPLACE FUNCTION public.get_server_time()
RETURNS BIGINT
LANGUAGE sql
STABLE
SET search_path = public, pg_temp
AS $$
    SELECT (EXTRACT(EPOCH FROM now()) * 1000)::BIGINT;
$$;

CREATE OR REPLACE FUNCTION public.generate_unique_room_code()
RETURNS TEXT
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
DECLARE
    chars CONSTANT TEXT := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    result TEXT := '';
    i INTEGER;
    is_unique BOOLEAN := false;
BEGIN
    WHILE NOT is_unique LOOP
        result := '';
        FOR i IN 1..6 LOOP
            result := result || substr(chars, floor(random() * length(chars) + 1)::integer, 1);
        END LOOP;
        IF NOT EXISTS (SELECT 1 FROM public.rooms WHERE code = result AND is_active = true) THEN
            is_unique := true;
        END IF;
    END LOOP;
    RETURN result;
END;
$$;

CREATE OR REPLACE FUNCTION public.create_room(
    p_display_name TEXT DEFAULT 'Host',
    p_avatar_url TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_code TEXT;
    v_room_id UUID;
    v_room_record RECORD;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required to create a room.';
    END IF;

    UPDATE public.rooms
    SET is_active = false, ended_at = now()
    WHERE admin_id = v_user_id AND is_active = true;

    v_code := public.generate_unique_room_code();

    INSERT INTO public.rooms (code, admin_id, is_active, created_at)
    VALUES (v_code, v_user_id, true, now())
    RETURNING id INTO v_room_id;

    INSERT INTO public.room_members (room_id, user_id, role, display_name, avatar_url, is_ready, joined_at)
    VALUES (v_room_id, v_user_id, 'admin', COALESCE(NULLIF(p_display_name, ''), 'Host'), p_avatar_url, true, now());

    INSERT INTO public.room_playback_state (
        room_id, current_track_id, current_track_metadata, is_playing,
        position_ms, scheduled_start_server_ms, updated_at_server, version, updated_by
    ) VALUES (
        v_room_id, NULL, NULL, false, 0, 0, now(), 1, v_user_id
    );

    SELECT * INTO v_room_record FROM public.rooms WHERE id = v_room_id;

    RETURN jsonb_build_object(
        'id', v_room_record.id,
        'code', v_room_record.code,
        'admin_id', v_room_record.admin_id,
        'is_active', v_room_record.is_active,
        'created_at', v_room_record.created_at
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.join_room(
    p_code TEXT,
    p_display_name TEXT DEFAULT 'Listener',
    p_avatar_url TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_room RECORD;
    v_member_count INTEGER;
    v_clean_code TEXT;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required to join a room.';
    END IF;

    v_clean_code := upper(trim(p_code));

    SELECT * INTO v_room
    FROM public.rooms
    WHERE code = v_clean_code AND is_active = true
    LIMIT 1;

    IF v_room IS NULL THEN
        IF EXISTS (SELECT 1 FROM public.rooms WHERE code = v_clean_code AND is_active = false) THEN
            RAISE EXCEPTION 'Room has ended.';
        ELSE
            RAISE EXCEPTION 'Room not found. Please check the 6-character code.';
        END IF;
    END IF;

    SELECT count(*) INTO v_member_count
    FROM public.room_members
    WHERE room_id = v_room.id AND left_at IS NULL;

    IF v_member_count >= 20 THEN
        RAISE EXCEPTION 'Room is full (maximum 20 listeners).';
    END IF;

    INSERT INTO public.room_members (room_id, user_id, role, display_name, avatar_url, is_ready, joined_at, left_at)
    VALUES (
        v_room.id,
        v_user_id,
        CASE WHEN v_room.admin_id = v_user_id THEN 'admin' ELSE 'listener' END,
        COALESCE(NULLIF(p_display_name, ''), 'Listener'),
        p_avatar_url,
        false,
        now(),
        NULL
    )
    ON CONFLICT (room_id, user_id) DO UPDATE
    SET left_at = NULL,
        display_name = EXCLUDED.display_name,
        avatar_url = EXCLUDED.avatar_url,
        joined_at = now();

    RETURN jsonb_build_object(
        'id', v_room.id,
        'code', v_room.code,
        'admin_id', v_room.admin_id,
        'is_active', v_room.is_active,
        'created_at', v_room.created_at
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.leave_room(p_room_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_is_admin BOOLEAN;
    v_next_controller UUID;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    UPDATE public.room_members
    SET left_at = now()
    WHERE room_id = p_room_id AND user_id = v_user_id;

    SELECT (admin_id = v_user_id) INTO v_is_admin
    FROM public.rooms
    WHERE id = p_room_id;

    IF v_is_admin THEN
        SELECT user_id INTO v_next_controller
        FROM public.room_members
        WHERE room_id = p_room_id AND left_at IS NULL AND role = 'controller'
        ORDER BY joined_at ASC
        LIMIT 1;

        IF v_next_controller IS NOT NULL THEN
            UPDATE public.rooms SET admin_id = v_next_controller WHERE id = p_room_id;
            UPDATE public.room_members SET role = 'admin' WHERE room_id = p_room_id AND user_id = v_next_controller;
        ELSE
            UPDATE public.rooms SET is_active = false, ended_at = now() WHERE id = p_room_id;
        END IF;
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.end_room(p_room_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_user_id UUID := auth.uid();
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.rooms WHERE id = p_room_id AND admin_id = v_user_id) THEN
        RAISE EXCEPTION 'Only the room host can end the room.';
    END IF;

    UPDATE public.rooms
    SET is_active = false, ended_at = now()
    WHERE id = p_room_id;

    UPDATE public.room_playback_state
    SET is_playing = false, updated_at_server = now(), version = version + 1, updated_by = v_user_id
    WHERE room_id = p_room_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.set_member_role(
    p_room_id UUID,
    p_target_user_id UUID,
    p_role TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_user_id UUID := auth.uid();
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.rooms WHERE id = p_room_id AND admin_id = v_user_id) THEN
        RAISE EXCEPTION 'Only the room host can change member permissions.';
    END IF;

    IF p_role NOT IN ('controller', 'listener') THEN
        RAISE EXCEPTION 'Invalid role. Only controller or listener can be assigned.';
    END IF;

    UPDATE public.room_members
    SET role = p_role
    WHERE room_id = p_room_id AND user_id = p_target_user_id AND left_at IS NULL;
END;
$$;

CREATE OR REPLACE FUNCTION public.remove_member(
    p_room_id UUID,
    p_target_user_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_user_id UUID := auth.uid();
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.rooms WHERE id = p_room_id AND admin_id = v_user_id) THEN
        RAISE EXCEPTION 'Only the room host can remove members.';
    END IF;

    UPDATE public.room_members
    SET left_at = now()
    WHERE room_id = p_room_id AND user_id = p_target_user_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.update_room_playback(
    p_room_id UUID,
    p_current_track_id TEXT,
    p_track_metadata JSONB,
    p_is_playing BOOLEAN,
    p_position_ms INTEGER,
    p_scheduled_start_server_ms BIGINT DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_role TEXT;
    v_updated RECORD;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    v_role := public.get_room_member_role(p_room_id, v_user_id);
    IF v_role NOT IN ('admin', 'controller') THEN
        RAISE EXCEPTION 'Only the host or a controller can update playback.';
    END IF;

    UPDATE public.room_playback_state
    SET current_track_id = p_current_track_id,
        current_track_metadata = p_track_metadata,
        is_playing = p_is_playing,
        position_ms = p_position_ms,
        scheduled_start_server_ms = p_scheduled_start_server_ms,
        updated_at_server = now(),
        version = version + 1,
        updated_by = v_user_id
    WHERE room_id = p_room_id
    RETURNING * INTO v_updated;

    RETURN to_jsonb(v_updated);
END;
$$;

CREATE OR REPLACE FUNCTION public.set_member_ready(
    p_room_id UUID,
    p_is_ready BOOLEAN
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    UPDATE public.room_members
    SET is_ready = p_is_ready
    WHERE room_id = p_room_id AND user_id = auth.uid() AND left_at IS NULL;
END;
$$;

CREATE OR REPLACE FUNCTION public.add_to_room_queue(
    p_room_id UUID,
    p_track_id TEXT,
    p_track_metadata JSONB,
    p_added_by_name TEXT DEFAULT 'Member'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_role TEXT;
    v_max_pos INTEGER;
    v_inserted RECORD;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    v_role := public.get_room_member_role(p_room_id, v_user_id);
    IF v_role NOT IN ('admin', 'controller') THEN
        RAISE EXCEPTION 'Only the host or a controller can add songs to the queue.';
    END IF;

    SELECT COALESCE(MAX(position), -1) + 1 INTO v_max_pos
    FROM public.room_queue
    WHERE room_id = p_room_id;

    INSERT INTO public.room_queue (
        room_id, track_id, track_metadata, position, added_by, added_by_name, created_at
    ) VALUES (
        p_room_id, p_track_id, p_track_metadata, v_max_pos, v_user_id,
        COALESCE(NULLIF(p_added_by_name, ''), 'Member'), now()
    )
    RETURNING * INTO v_inserted;

    RETURN to_jsonb(v_inserted);
END;
$$;

CREATE OR REPLACE FUNCTION public.remove_from_room_queue(
    p_room_id UUID,
    p_queue_item_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_role TEXT;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    v_role := public.get_room_member_role(p_room_id, v_user_id);
    IF v_role NOT IN ('admin', 'controller') THEN
        RAISE EXCEPTION 'Only the host or a controller can remove songs from the queue.';
    END IF;

    DELETE FROM public.room_queue
    WHERE id = p_queue_item_id AND room_id = p_room_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.reorder_room_queue(
    p_room_id UUID,
    p_item_ids UUID[]
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_role TEXT;
    i INTEGER;
    v_len INTEGER;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    v_role := public.get_room_member_role(p_room_id, v_user_id);
    IF v_role NOT IN ('admin', 'controller') THEN
        RAISE EXCEPTION 'Only the host or a controller can reorder the queue.';
    END IF;

    v_len := COALESCE(array_length(p_item_ids, 1), 0);
    FOR i IN 1..v_len LOOP
        UPDATE public.room_queue
        SET position = i - 1
        WHERE id = p_item_ids[i] AND room_id = p_room_id;
    END LOOP;
END;
$$;

-- 9. LEAST-PRIVILEGE GRANTS
REVOKE EXECUTE ON FUNCTION public.prevent_member_role_self_escalation() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.generate_unique_room_code() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.is_room_active_member(UUID, UUID) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.get_room_member_role(UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_room_active_member(UUID, UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_room_member_role(UUID, UUID) TO authenticated;

REVOKE EXECUTE ON FUNCTION public.create_room(TEXT, TEXT) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.join_room(TEXT, TEXT, TEXT) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.leave_room(UUID) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.end_room(UUID) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.set_member_role(UUID, UUID, TEXT) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.remove_member(UUID, UUID) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.update_room_playback(UUID, TEXT, JSONB, BOOLEAN, INTEGER, BIGINT) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.set_member_ready(UUID, BOOLEAN) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.add_to_room_queue(UUID, TEXT, JSONB, TEXT) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.remove_from_room_queue(UUID, UUID) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.reorder_room_queue(UUID, UUID[]) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.create_room(TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.join_room(TEXT, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.leave_room(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.end_room(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.set_member_role(UUID, UUID, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.remove_member(UUID, UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.update_room_playback(UUID, TEXT, JSONB, BOOLEAN, INTEGER, BIGINT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.set_member_ready(UUID, BOOLEAN) TO authenticated;
GRANT EXECUTE ON FUNCTION public.add_to_room_queue(UUID, TEXT, JSONB, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.remove_from_room_queue(UUID, UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.reorder_room_queue(UUID, UUID[]) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_server_time() TO anon, authenticated;
