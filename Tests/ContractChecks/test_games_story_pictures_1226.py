"""games-1226: story pictures. Source checks only; no Swift is compiled or run."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class StoryPictures1226(unittest.TestCase):
    def test_all_three_chapter_calls_pass_the_page_reader(self):
        play = (ROOT / 'App/PlayExperienceView.swift').read_text()
        calls = play.split('ChapterStoryView(chapterID:')[1:]
        self.assertEqual(len(calls), 3)
        for call in calls:
            arguments = call.split('nodeDestination:', 1)[0]
            self.assertIn('imageReader: narrativeImageReader, castModel: castModel', arguments)

    def test_the_page_reader_is_only_the_one_the_session_was_given(self):
        play = (ROOT / 'App/PlayExperienceView.swift').read_text()
        host = (ROOT / 'App/SessionPlayRuntimeView.swift').read_text()
        session = (ROOT / 'App/AppSession.swift').read_text()
        self.assertIn('var narrativeImageReader: (any RetainedPublicImageReading)? = nil', play)
        self.assertNotIn('RetainedPublicImageReader(', play)
        self.assertIn('narrativeImageReader: session.journeyNarrativeImageReader', host)
        self.assertIn('{ runtimeDependencies.journeyNarrativeImageReader }', session)

    def test_the_release_reader_takes_the_play_picture_hosts_only(self):
        lease = (ROOT / 'App/ReviewedPlayerWriteLeases.swift').read_text()
        maker = lease.split('func storyPictureReader(', 1)[1].split('func sessionDependencies(', 1)[0]
        self.assertIn('playConfiguration(context)?.artworkHosts, !hosts.isEmpty else { return nil }', maker)
        self.assertIn('RetainedPublicImageReader(enabled: true, origins: Set(hosts.map { "https://" + $0 }))', maker)
        self.assertEqual(lease.count('RetainedPublicImageReader('), 1)
        self.assertIn('journeyNarrativeImageReader: storyPictureReader(context),', lease)

    def test_a_refused_host_has_no_retry_and_a_bare_picture_has_the_chapter_name(self):
        story = (ROOT / 'App/ChapterStoryView.swift').read_text()
        refused = story.split('} catch RetainedImageFailure.disabled {', 1)[1].split('} catch {', 1)[0]
        self.assertNotIn('failed = true', refused)
        self.assertIn('[caption, chapterPosition?.name, chapter?.title]', story)
        self.assertIn('name: pictureName(segment.alt))', story)
        self.assertIn('name: pictureName(item.line))', story)


if __name__ == '__main__':
    unittest.main()
