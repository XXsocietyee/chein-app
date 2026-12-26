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


if __name__ == '__main__':
    unittest.main()
