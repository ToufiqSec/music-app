-- ============================================================================
-- Migration: Add INSERT RLS policies for Listen Together fallback path
-- Applied to project pxyyzwxvqrbedvlbtltq as version 20261230075713
-- ============================================================================
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'rooms'
          AND policyname = 'Authenticated users can create their own room'
    ) THEN
        CREATE POLICY "Authenticated users can create their own room"
            ON public.rooms FOR INSERT TO authenticated
            WITH CHECK (auth.uid() IS NOT NULL AND admin_id = auth.uid());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'room_members'
          AND policyname = 'Authenticated users can insert their own membership'
    ) THEN
        CREATE POLICY "Authenticated users can insert their own membership"
            ON public.room_members FOR INSERT TO authenticated
            WITH CHECK (
                auth.uid() IS NOT NULL
                AND user_id = auth.uid()
                AND (
                    role = 'listener'
                    OR (
                        role = 'admin'
                        AND EXISTS (
                            SELECT 1 FROM public.rooms
                            WHERE id = room_members.room_id
                              AND admin_id = auth.uid()
                        )
                    )
                )
            );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'room_playback_state'
          AND policyname = 'Room admin can initialize playback state'
    ) THEN
        CREATE POLICY "Room admin can initialize playback state"
            ON public.room_playback_state FOR INSERT TO authenticated
            WITH CHECK (
                auth.uid() IS NOT NULL
                AND EXISTS (
                    SELECT 1 FROM public.rooms
                    WHERE id = room_playback_state.room_id
                      AND admin_id = auth.uid()
                )
            );
    END IF;
END $$;
